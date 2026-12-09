package com.rchrdariza.retropod

import android.content.Intent
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

class SpotifyAudioServiceActivity : AudioServiceActivity() {
    private var spotifyBridge: SpotifyMethodBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        spotifyBridge?.dispose()
        spotifyBridge = SpotifyMethodBridge(this, flutterEngine)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        val handled = spotifyBridge?.onActivityResult(requestCode, resultCode, data) ?: false
        if (!handled) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onDestroy() {
        spotifyBridge?.dispose()
        spotifyBridge = null
        super.onDestroy()
    }
}
