package com.abumohamed.store;

import android.Manifest;
import android.os.Build;
import android.os.Bundle;
import android.webkit.WebChromeClient;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.app.ActivityCompat;
import com.google.firebase.messaging.FirebaseMessaging;

public class MainActivity extends AppCompatActivity {
    // Replace with the deployed HTTPS URL of the store before building the APK.
    private static final String STORE_URL = "https://abo-mohamed-astor.web.app/";
    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (Build.VERSION.SDK_INT >= 33) ActivityCompat.requestPermissions(this, new String[]{Manifest.permission.POST_NOTIFICATIONS}, 20);
        FirebaseMessaging.getInstance().getToken()
            .addOnCompleteListener(task -> {
                if (task.isSuccessful() && task.getResult() != null) {
                    StoreMessagingService.registerToken(getApplicationContext(), task.getResult());
                }
            });
        WebView web = new WebView(this);
        web.getSettings().setJavaScriptEnabled(true);
        web.getSettings().setDomStorageEnabled(true);
        // Mark the native WebView so app-only layout fixes do not affect mobile browsers.
        web.getSettings().setUserAgentString(web.getSettings().getUserAgentString() + " AbuMohamedApp");
        web.setWebViewClient(new WebViewClient());
        web.setWebChromeClient(new WebChromeClient());
        setContentView(web);
        web.loadUrl(STORE_URL);
    }
    @Override public void onBackPressed() { super.onBackPressed(); }
}
