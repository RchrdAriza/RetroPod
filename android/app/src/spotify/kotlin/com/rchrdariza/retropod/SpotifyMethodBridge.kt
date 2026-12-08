package com.rchrdariza.retropod

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import com.spotify.android.appremote.api.ConnectionParams
import com.spotify.android.appremote.api.Connector
import com.spotify.android.appremote.api.SpotifyAppRemote
import com.spotify.protocol.client.Subscription
import com.spotify.protocol.types.Image
import com.spotify.protocol.types.ImageUri
import com.spotify.protocol.types.PlayerState
import com.spotify.sdk.android.auth.AuthorizationClient
import com.spotify.sdk.android.auth.AuthorizationRequest
import com.spotify.sdk.android.auth.AuthorizationResponse
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.atomic.AtomicBoolean

class SpotifyMethodBridge(
    private val activity: Activity,
    flutterEngine: FlutterEngine,
) : MethodChannel.MethodCallHandler {
    private val methodChannel = MethodChannel(
        flutterEngine.dartExecutor.binaryMessenger,
        CHANNEL_NAME,
    )
    private val playerStateChannel = EventChannel(
        flutterEngine.dartExecutor.binaryMessenger,
        PLAYER_STATE_CHANNEL,
    )
    private val connectionStatusChannel = EventChannel(
        flutterEngine.dartExecutor.binaryMessenger,
        CONNECTION_STATUS_CHANNEL,
    )

    private val mainHandler = Handler(Looper.getMainLooper())
    private var spotifyAppRemote: SpotifyAppRemote? = null
    private var pendingAuthResult: MethodChannel.Result? = null
    private var playerStateSubscription: Subscription<PlayerState>? = null
    private var playerStateSink: EventChannel.EventSink? = null
    private var connectionStatusSink: EventChannel.EventSink? = null

    private fun runOnMain(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            block()
        } else {
            mainHandler.post(block)
        }
    }

    init {
        methodChannel.setMethodCallHandler(this)
        playerStateChannel.setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    playerStateSink = events
                    subscribePlayerState()
                }

                override fun onCancel(arguments: Any?) {
                    playerStateSubscription?.cancel()
                    playerStateSubscription = null
                    playerStateSink = null
                }
            },
        )
        connectionStatusChannel.setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    connectionStatusSink = events
                }

                override fun onCancel(arguments: Any?) {
                    connectionStatusSink = null
                }
            },
        )
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(true)
            "getAccessToken" -> getAccessToken(
                clientId = call.argument("clientId"),
                redirectUrl = call.argument("redirectUrl"),
                scope = call.argument("scope"),
                result = result,
            )
            "connect" -> connect(
                clientId = call.argument("clientId"),
                redirectUrl = call.argument("redirectUrl"),
                result = result,
            )
            "disconnect" -> disconnect(result)
            "resume" -> runPlayerCommand(result) { remote -> remote.playerApi.resume() }
            "pause" -> runPlayerCommand(result) { remote -> remote.playerApi.pause() }
            "skipNext" -> runPlayerCommand(result) { remote -> remote.playerApi.skipNext() }
            "skipPrevious" -> runPlayerCommand(result) { remote -> remote.playerApi.skipPrevious() }
            "toggleShuffle" -> runPlayerCommand(result) { remote -> remote.playerApi.toggleShuffle() }
            "seekTo" -> {
                val positionMs = call.argument<Number>("positionMs")?.toLong()
                if (positionMs == null) {
                    result.error("INVALID_ARGS", "positionMs is required", null)
                    return
                }
                runPlayerCommand(result) { remote -> remote.playerApi.seekTo(positionMs) }
            }
            "setRepeatMode" -> {
                val mode = call.argument<Int>("repeatMode")
                if (mode == null) {
                    result.error("INVALID_ARGS", "repeatMode is required", null)
                    return
                }
                runPlayerCommand(result) { remote -> remote.playerApi.setRepeat(mode) }
            }
            "playUri" -> {
                val uri = call.argument<String>("spotifyUri")
                if (uri.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "spotifyUri is required", null)
                    return
                }
                runPlayerCommand(result) { remote -> remote.playerApi.play(uri) }
            }
            "skipToIndex" -> {
                val uri = call.argument<String>("spotifyUri")
                val trackIndex = call.argument<Int>("trackIndex")
                if (uri.isNullOrBlank() || trackIndex == null) {
                    result.error("INVALID_ARGS", "spotifyUri and trackIndex are required", null)
                    return
                }
                runPlayerCommand(result) { remote ->
                    remote.playerApi.skipToIndex(uri, trackIndex)
                }
            }
            "getImage" -> getImage(
                rawUri = call.argument("imageUri"),
                result = result,
            )
            else -> result.notImplemented()
        }
    }

    private fun getAccessToken(
        clientId: String?,
        redirectUrl: String?,
        scope: String?,
        result: MethodChannel.Result,
    ) {
        if (clientId.isNullOrBlank() || redirectUrl.isNullOrBlank()) {
            result.error("INVALID_ARGS", "clientId and redirectUrl are required", null)
            return
        }
        if (pendingAuthResult != null) {
            result.error("AUTH_PENDING", "Another Spotify auth request is in progress", null)
            return
        }
        pendingAuthResult = result
        val scopes = scope
            ?.split(",")
            ?.map { it.trim() }
            ?.filter { it.isNotEmpty() }
            ?.toTypedArray()
            ?: emptyArray()
        val request = AuthorizationRequest.Builder(
            clientId,
            AuthorizationResponse.Type.TOKEN,
            redirectUrl,
        )
            .setScopes(scopes)
            .build()
        AuthorizationClient.openLoginActivity(activity, AUTH_REQUEST_CODE, request)
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != AUTH_REQUEST_CODE) {
            return false
        }
        val pending = pendingAuthResult
        pendingAuthResult = null
        if (pending == null) {
            return true
        }
        val response = AuthorizationClient.getResponse(resultCode, data)
        when (response.type) {
            AuthorizationResponse.Type.TOKEN -> pending.success(response.accessToken)
            AuthorizationResponse.Type.ERROR -> pending.error(
                "AUTH_ERROR",
                response.error ?: "Spotify authorization failed",
                null,
            )
            else -> pending.error("AUTH_CANCELLED", "Spotify authorization cancelled", null)
        }
        return true
    }

    private fun connect(
        clientId: String?,
        redirectUrl: String?,
        result: MethodChannel.Result,
    ) {
        if (clientId.isNullOrBlank() || redirectUrl.isNullOrBlank()) {
            result.error("INVALID_ARGS", "clientId and redirectUrl are required", null)
            return
        }
        disconnectRemoteOnly()
        val params = ConnectionParams.Builder(clientId)
            .setRedirectUri(redirectUrl)
            .showAuthView(true)
            .build()
        val replied = AtomicBoolean(false)
        val connectedAtLeastOnce = AtomicBoolean(false)
        SpotifyAppRemote.connect(
            activity.applicationContext,
            params,
            object : Connector.ConnectionListener {
                override fun onConnected(appRemote: SpotifyAppRemote) {
                    runOnMain {
                        spotifyAppRemote = appRemote
                        connectedAtLeastOnce.set(true)
                        subscribePlayerState()
                        emitConnectionStatus(connected = true, errorMessage = null)
                        if (replied.compareAndSet(false, true)) {
                            result.success(true)
                        }
                    }
                }

                override fun onFailure(throwable: Throwable) {
                    val message = throwable.message ?: throwable::class.java.simpleName
                    runOnMain {
                        if (connectedAtLeastOnce.get()) {
                            spotifyAppRemote = null
                            emitConnectionStatus(connected = false, errorMessage = message)
                        } else if (replied.compareAndSet(false, true)) {
                            result.error("CONNECT_ERROR", message, null)
                        }
                    }
                }
            },
        )
    }

    private fun disconnect(result: MethodChannel.Result) {
        disconnectRemoteOnly()
        emitConnectionStatus(connected = false, errorMessage = null)
        result.success(true)
    }

    private fun disconnectRemoteOnly() {
        playerStateSubscription?.cancel()
        playerStateSubscription = null
        val remote = spotifyAppRemote
        spotifyAppRemote = null
        if (remote != null) {
            SpotifyAppRemote.disconnect(remote)
        }
    }

    private fun subscribePlayerState() {
        playerStateSubscription?.cancel()
        playerStateSubscription = null
        val remote = spotifyAppRemote ?: return
        if (playerStateSink == null) {
            return
        }
        val subscription = remote.playerApi.subscribeToPlayerState()
        subscription.setEventCallback { state ->
            runOnMain {
                playerStateSink?.success(serializePlayerState(state))
            }
        }
        subscription.setErrorCallback { throwable ->
            runOnMain {
                playerStateSink?.error(
                    "PLAYER_STATE_ERROR",
                    throwable.message ?: "Error reading Spotify player state",
                    null,
                )
            }
        }
        playerStateSubscription = subscription
    }

    private fun runPlayerCommand(
        result: MethodChannel.Result,
        block: (SpotifyAppRemote) -> com.spotify.protocol.client.CallResult<*>,
    ) {
        val remote = spotifyAppRemote
        if (remote == null || !remote.isConnected) {
            result.error("NOT_CONNECTED", "Spotify App Remote is not connected", null)
            return
        }
        block(remote)
            .setResultCallback { runOnMain { result.success(true) } }
            .setErrorCallback { throwable ->
                runOnMain {
                    result.error(
                        "COMMAND_ERROR",
                        throwable.message ?: "Spotify player command failed",
                        null,
                    )
                }
            }
    }

    private fun getImage(rawUri: String?, result: MethodChannel.Result) {
        if (rawUri.isNullOrBlank()) {
            result.success(null)
            return
        }
        val remote = spotifyAppRemote
        if (remote == null || !remote.isConnected) {
            result.success(null)
            return
        }
        remote.imagesApi
            .getImage(ImageUri(rawUri), Image.Dimension.LARGE)
            .setResultCallback { bitmap ->
                val stream = ByteArrayOutputStream()
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
                runOnMain { result.success(stream.toByteArray()) }
            }
            .setErrorCallback {
                runOnMain { result.success(null) }
            }
    }

    private fun emitConnectionStatus(connected: Boolean, errorMessage: String?) {
        connectionStatusSink?.success(
            mapOf(
                "connected" to connected,
                "errorMessage" to errorMessage,
            ),
        )
    }

    private fun serializePlayerState(state: PlayerState): Map<String, Any?> {
        val track = state.track
        val trackMap = if (track != null) {
            mapOf(
                "name" to track.name,
                "uri" to track.uri,
                "duration" to track.duration.toInt(),
                "artistName" to track.artist?.name,
                "albumName" to track.album?.name,
                "imageUriRaw" to track.imageUri?.raw,
            )
        } else {
            null
        }
        return mapOf(
            "isPaused" to state.isPaused,
            "playbackPosition" to state.playbackPosition.toInt(),
            "isShuffling" to state.playbackOptions.isShuffling,
            "repeatMode" to state.playbackOptions.repeatMode,
            "track" to trackMap,
        )
    }

    fun dispose() {
        pendingAuthResult?.error("DISPOSED", "Activity destroyed", null)
        pendingAuthResult = null
        disconnectRemoteOnly()
        methodChannel.setMethodCallHandler(null)
        playerStateChannel.setStreamHandler(null)
        connectionStatusChannel.setStreamHandler(null)
        playerStateSink = null
        connectionStatusSink = null
    }

    companion object {
        private const val CHANNEL_NAME = "retropod/spotify"
        private const val PLAYER_STATE_CHANNEL = "retropod/spotify/player_state"
        private const val CONNECTION_STATUS_CHANNEL = "retropod/spotify/connection_status"
        private const val AUTH_REQUEST_CODE = 1337
    }
}
