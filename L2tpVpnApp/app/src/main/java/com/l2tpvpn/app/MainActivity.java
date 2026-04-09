package com.l2tpvpn.app;

import android.Manifest;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.net.VpnService;
import android.os.Build;
import android.os.Bundle;
import android.text.TextUtils;
import android.text.method.ScrollingMovementMethod;
import android.view.View;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

public class MainActivity extends AppCompatActivity {
    private static final int VPN_REQUEST_CODE = 100;
    private static final int PERMISSION_REQUEST_CODE = 200;

    private EditText mServerInput, mUsernameInput, mPasswordInput, mPskInput;
    private CheckBox mAutoConnect;
    private Button mConnectButton, mDisconnectButton;
    private ProgressBar mProgressBar;
    private TextView mStatusText, mStatusIndicator, mLogText;

    private SharedPreferences mPrefs;

    private final BroadcastReceiver mReceiver = new BroadcastReceiver() {
        @Override
        public void onReceive(Context context, Intent intent) {
            if (L2tpVpnService.ACTION_STATE_CHANGED.equals(intent.getAction())) {
                String state = intent.getStringExtra(L2tpVpnService.EXTRA_STATE);
                String message = intent.getStringExtra(L2tpVpnService.EXTRA_MESSAGE);
                updateUI(state, message);
            } else if (L2tpVpnService.ACTION_LOG_MESSAGE.equals(intent.getAction())) {
                String log = intent.getStringExtra(L2tpVpnService.EXTRA_LOG);
                appendLog(log);
            }
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);
        mPrefs = getSharedPreferences("l2tp_vpn", MODE_PRIVATE);
        initViews();
        loadConfig();
    }

    private void initViews() {
        mServerInput = findViewById(R.id.input_server);
        mUsernameInput = findViewById(R.id.input_username);
        mPasswordInput = findViewById(R.id.input_password);
        mPskInput = findViewById(R.id.input_psk);
        mAutoConnect = findViewById(R.id.cb_auto_connect);
        mConnectButton = findViewById(R.id.btn_connect);
        mDisconnectButton = findViewById(R.id.btn_disconnect);
        mProgressBar = findViewById(R.id.progress_bar);
        mStatusText = findViewById(R.id.tv_status);
        mStatusIndicator = findViewById(R.id.tv_status_indicator);

        // Add log view
        mLogText = new TextView(this);
        mLogText.setTextSize(12);
        mLogText.setTypeface(android.graphics.Typeface.MONOSPACE);
        mLogText.setMovementMethod(new ScrollingMovementMethod());
        mLogText.setPadding(16, 16, 16, 16);
        mLogText.setBackgroundColor(0x00000000);
        mLogText.setTextColor(0xFFB7F8C4);
        mLogText.setText("Connection log will appear here...\n");

        // Add log view to layout
        View parent = findViewById(R.id.tv_info);
        if (parent != null && parent.getParent() instanceof android.view.ViewGroup) {
            android.view.ViewGroup group = (android.view.ViewGroup) parent.getParent();
            int idx = group.indexOfChild(parent);
            group.removeView(parent);
            group.addView(mLogText, idx, new android.widget.FrameLayout.LayoutParams(
                android.view.ViewGroup.LayoutParams.MATCH_PARENT,
                android.view.ViewGroup.LayoutParams.MATCH_PARENT));
            group.addView(parent, idx + 1);
        }

        mConnectButton.setOnClickListener(v -> connectVpn());
        mDisconnectButton.setOnClickListener(v -> disconnectVpn());
        
        // Add Native L2TP button handler
        View btnNative = findViewById(R.id.btn_native_l2tp);
        if (btnNative != null) {
            btnNative.setOnClickListener(v -> {
                Intent intent = new Intent(this, NativeL2tpActivity.class);
                startActivity(intent);
            });
        }
        
        updateUI(L2tpVpnService.STATE_DISCONNECTED, null);
    }

    private void loadConfig() {
        mServerInput.setText(mPrefs.getString("server", ""));
        mUsernameInput.setText(mPrefs.getString("username", ""));
        mPasswordInput.setText(mPrefs.getString("password", ""));
        mPskInput.setText(mPrefs.getString("psk", ""));
        mAutoConnect.setChecked(mPrefs.getBoolean("auto_connect", false));
    }

    private void saveConfig() {
        mPrefs.edit()
                .putString("server", mServerInput.getText().toString().trim())
                .putString("username", mUsernameInput.getText().toString().trim())
                .putString("password", mPasswordInput.getText().toString())
                .putString("psk", mPskInput.getText().toString())
                .putBoolean("auto_connect", mAutoConnect.isChecked())
                .apply();
    }

    private void connectVpn() {
        String server = mServerInput.getText().toString().trim();
        if (TextUtils.isEmpty(server)) {
            mServerInput.setError("Server required");
            return;
        }
        saveConfig();
        mLogText.setText("");

        Intent intent = VpnService.prepare(this);
        if (intent != null) {
            startActivityForResult(intent, VPN_REQUEST_CODE);
        } else {
            onActivityResult(VPN_REQUEST_CODE, RESULT_OK, null);
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == VPN_REQUEST_CODE && resultCode == RESULT_OK) {
            startVpnService();
        } else if (requestCode == VPN_REQUEST_CODE) {
            Toast.makeText(this, "VPN permission denied", Toast.LENGTH_SHORT).show();
        }
    }

    private void startVpnService() {
        Intent vpnIntent = new Intent(this, L2tpVpnService.class);
        vpnIntent.setAction(L2tpVpnService.ACTION_CONNECT);
        vpnIntent.putExtra("server", mServerInput.getText().toString().trim());
        vpnIntent.putExtra("username", mUsernameInput.getText().toString().trim());
        vpnIntent.putExtra("password", mPasswordInput.getText().toString());
        vpnIntent.putExtra("psk", mPskInput.getText().toString());
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(vpnIntent);
        } else {
            startService(vpnIntent);
        }
    }

    private void disconnectVpn() {
        Intent intent = new Intent(this, L2tpVpnService.class);
        intent.setAction(L2tpVpnService.ACTION_DISCONNECT);
        startService(intent);
    }

    private void updateUI(String state, String message) {
        runOnUiThread(() -> {
            switch (state) {
                case L2tpVpnService.STATE_CONNECTING:
                    mStatusIndicator.setText("● CONNECTING");
                    mStatusIndicator.setTextColor(0xFFFF9800);
                    mStatusText.setText(message != null ? message : "Connecting...");
                    mProgressBar.setVisibility(View.VISIBLE);
                    mConnectButton.setEnabled(false);
                    mDisconnectButton.setEnabled(true);
                    break;
                case L2tpVpnService.STATE_CONNECTED:
                    mStatusIndicator.setText("● CONNECTED");
                    mStatusIndicator.setTextColor(0xFF4CAF50);
                    mStatusText.setText("VPN tunnel is active");
                    mProgressBar.setVisibility(View.GONE);
                    mConnectButton.setEnabled(false);
                    mDisconnectButton.setEnabled(true);
                    break;
                case L2tpVpnService.STATE_FAILED:
                    mStatusIndicator.setText("● FAILED");
                    mStatusIndicator.setTextColor(0xFFF44336);
                    mStatusText.setText(message != null ? message : "Connection failed");
                    mProgressBar.setVisibility(View.GONE);
                    mConnectButton.setEnabled(true);
                    mDisconnectButton.setEnabled(false);
                    break;
                default:
                    mStatusIndicator.setText("● DISCONNECTED");
                    mStatusIndicator.setTextColor(0xFF9E9E9E);
                    mStatusText.setText("Ready to connect");
                    mProgressBar.setVisibility(View.GONE);
                    mConnectButton.setEnabled(true);
                    mDisconnectButton.setEnabled(false);
                    break;
            }
        });
    }

    private void appendLog(String msg) {
        runOnUiThread(() -> {
            mLogText.append(msg + "\n");
            int scrollAmount = Math.max(0, mLogText.getLayout() != null
                    ? mLogText.getLayout().getLineTop(mLogText.getLineCount()) - mLogText.getHeight()
                    : 0);
            mLogText.scrollTo(0, scrollAmount);
        });
    }

    @Override
    protected void onResume() {
        super.onResume();
        IntentFilter filter = new IntentFilter();
        filter.addAction(L2tpVpnService.ACTION_STATE_CHANGED);
        filter.addAction(L2tpVpnService.ACTION_LOG_MESSAGE);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(mReceiver, filter, RECEIVER_NOT_EXPORTED);
        } else {
            registerReceiver(mReceiver, filter);
        }
    }

    @Override
    protected void onPause() {
        super.onPause();
        try { unregisterReceiver(mReceiver); } catch (Exception e) {}
    }
}
