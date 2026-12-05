package com.abumohamed.store;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import androidx.core.app.NotificationCompat;
import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;
import java.net.HttpURLConnection;
import java.net.URL;
import java.io.OutputStream;
import org.json.JSONObject;

public class StoreMessagingService extends FirebaseMessagingService {
    private static final String CHANNEL = "abu_mohamed_offers";
    private static final String REGISTER_URL = "https://srxxqxsdxbkzeqnwlrpg.supabase.co/functions/v1/register-device";
    private static final String SUPABASE_PUBLIC_KEY = "sb_publishable_YzFvcswQHzMiNBIl435rnw_whLXXSYs";

    @Override public void onNewToken(String token) {
        registerToken(getApplicationContext(), token);
    }

    // Also called at app startup: Firebase may have issued the first token before
    // the messaging service's onNewToken callback was observed by the app.
    public static void registerToken(Context context, String token) {
        if (token == null || token.length() < 40) return;
        new Thread(() -> {
            HttpURLConnection c = null;
            try {
                c = (HttpURLConnection) new URL(REGISTER_URL).openConnection();
                c.setRequestMethod("POST");
                c.setDoOutput(true);
                c.setConnectTimeout(15000);
                c.setReadTimeout(15000);
                c.setRequestProperty("Content-Type", "application/json; charset=utf-8");
                c.setRequestProperty("apikey", SUPABASE_PUBLIC_KEY);
                c.setRequestProperty("Authorization", "Bearer " + SUPABASE_PUBLIC_KEY);
                JSONObject payload = new JSONObject();
                payload.put("token", token);
                try (OutputStream os = c.getOutputStream()) {
                    os.write(payload.toString().getBytes("UTF-8"));
                }
                int response = c.getResponseCode();
                android.util.Log.i("StoreMessaging", "Device registration response: " + response);
            } catch (Exception e) {
                android.util.Log.w("StoreMessaging", "Could not register FCM token", e);
            } finally {
                if (c != null) c.disconnect();
            }
        }).start();
    }

    @Override public void onMessageReceived(RemoteMessage message) {
        String title = message.getNotification() != null ? message.getNotification().getTitle() : message.getData().get("title");
        String body = message.getNotification() != null ? message.getNotification().getBody() : message.getData().get("body");
        showNotification(title == null ? "منظفات أبو محمد" : title, body == null ? "لديك إشعار جديد" : body);
    }

    private void showNotification(String title, String body) {
        NotificationManager manager = getSystemService(NotificationManager.class);
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(new NotificationChannel(CHANNEL, "إشعارات المتجر", NotificationManager.IMPORTANCE_DEFAULT));
        }
        Intent open = new Intent(this, MainActivity.class);
        open.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        PendingIntent pending = PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        manager.notify((int) System.currentTimeMillis(), new NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(new NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(pending)
            .build());
    }
}
