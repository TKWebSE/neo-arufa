package jp.neoalpha;
import android.app.*;
import android.os.*;
import android.content.*;
import android.provider.Settings;
import android.webkit.*;
import org.json.*;
import static jp.neoalpha.Daily.*;

public class Main extends Activity implements SharedPreferences.OnSharedPreferenceChangeListener {
 WebView web;
 boolean ready;
 String open;
 public void onCreate(Bundle b){
  super.onCreate(b);
  nm(this).createNotificationChannel(new NotificationChannel(CHANNEL,"毎日の記録",NotificationManager.IMPORTANCE_DEFAULT));
  web=new WebView(this);
  web.setBackgroundColor(0xff000117);
  web.setOnApplyWindowInsetsListener((v,insets)->{
   v.setPadding(0,insets.getSystemWindowInsetTop(),0,insets.getSystemWindowInsetBottom());return insets;
  });
  setContentView(web);
  web.getSettings().setJavaScriptEnabled(true);
  web.getSettings().setAllowFileAccess(false);
  web.getSettings().setAllowContentAccess(false);
  web.setWebViewClient(new WebViewClient(){
   public boolean shouldOverrideUrlLoading(WebView w,WebResourceRequest r){return true;}
  });
  web.addJavascriptInterface(this,"Android");
  handle(getIntent());
  web.loadUrl("file:///android_asset/index.html");
 }
 void handle(Intent i){
  String s=i.getStringExtra("date");
  if(s!=null&&s.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}"))open=s;
  i.removeExtra("date");
 }
 protected void onNewIntent(Intent i){super.onNewIntent(i);handle(i);refresh(false);}
 protected void onResume(){
  super.onResume();db(this).registerOnSharedPreferenceChangeListener(this);
  refresh(false);
 }
 protected void onPause(){db(this).unregisterOnSharedPreferenceChangeListener(this);super.onPause();}
 public void onSharedPreferenceChanged(SharedPreferences p,String key){if("log".equals(key))refresh(false);}
 public void onRequestPermissionsResult(int code,String[] perms,int[] results){refresh(false);}
 void error(){web.evaluateJavascript("document.getElementById('error').textContent='記録・通知設定を確認し、再度お試しください。'",null);}
 void refresh(boolean saved){
  if(!ready)return;
  try{
   try{schedule(this);}catch(Exception e){db(this).edit().putBoolean("failed",true).apply();}
   SharedPreferences p=db(this);
   JSONObject d=new JSONObject().put("log",log(this)).put("setup",p.contains("time"))
    .put("time",p.getString("time","22:00")).put("enabled",p.getBoolean("enabled",false))
    .put("allowed",allowed(this)).put("saved",saved).put("open",open);
   if(p.getBoolean("failed",false)){
    d.put("error","通知の処理に失敗しました。記録をご確認ください。");
    p.edit().remove("failed").apply();
   }
   open=null;
   web.evaluateJavascript("window.receive("+d+")",null);
  }catch(Exception e){error();}
 }
 @JavascriptInterface public void post(String json){
  runOnUiThread(()->{
   try{
    JSONObject m=new JSONObject(json);
    String op=m.getString("op");
    if(op.equals("load"))ready=true;
    if(op.equals("system")){
     startActivity(new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE,getPackageName()));return;
    }
    if(op.equals("answer"))answer(this,m.getString("date"),m.get("value"),false);
    if(op.equals("save")){
     boolean en=m.getBoolean("enabled");
     String time=m.getString("time");
     java.time.LocalTime.parse(time);
     SharedPreferences p=db(this);
     boolean before=p.getBoolean("enabled",false);
     String old=p.getString("time",null);
     if(!p.edit().putBoolean("enabled",en).putString("time",time).commit()){
      p.edit().putBoolean("enabled",before).putString("time",old).commit();
      error();return;
     }
     if(en&&!time.equals(old))cancelDay(this,java.time.LocalDate.now().toString());
     if(en&&Build.VERSION.SDK_INT>=33&&!nm(this).areNotificationsEnabled())
      requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"},1);
    }
    refresh(op.equals("save"));
   }catch(Exception e){error();}
  });
 }
}
