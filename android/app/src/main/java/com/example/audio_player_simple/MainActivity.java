package com.example.audio_player_simple;

import android.os.Build;
import com.ryanheise.audioservice.AudioServiceActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends AudioServiceActivity {
    @Override
    public void configureFlutterEngine(FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);
        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(),
                "audio_player/device").setMethodCallHandler((call, result) -> {
            if (call.method.equals("androidSdkInt")) {
                result.success(Build.VERSION.SDK_INT);
            } else {
                result.notImplemented();
            }
        });
    }
}
