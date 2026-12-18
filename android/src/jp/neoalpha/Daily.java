package jp.neoalpha;
import android.app.*;
import android.content.*;
import java.time.*;
import org.json.*;

public class Daily extends BroadcastReceiver {
 static final int FLAGS=PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT;
 static final String CHANNEL="daily";
 static SharedPreferences db(Context c){return c.getSharedPreferences("neo",0);}
 static NotificationManager nm(Context c){return c.getSystemService(NotificationManager.class);}
 static JSONObject log(Context c)throws JSONException{return new JSONObject(db(c).getString("log","{}"));}
 static boolean allowed(Context c){
  NotificationChannel channel=nm(c).getNotificationChannel(CHANNEL);
  return nm(c).areNotificationsEnabled()&&(channel==null||channel.getImportance()!=0);
 }
 static PendingIntent alarm(Context c,String day,int flags){
  Intent i=new Intent(c,Daily.class).setAction("daily."+day).putExtra("date",day);
  return PendingIntent.getBroadcast(c,0,i,flags|PendingIntent.FLAG_IMMUTABLE);
 }
 static void cancelDay(Context c,String day){
  PendingIntent pi=alarm(c,day,PendingIntent.FLAG_NO_CREATE);
  if(pi!=null)c.getSystemService(AlarmManager.class).cancel(pi);
 }
 static void schedule(Context c)throws JSONException{
  SharedPreferences p=db(c);
  AlarmManager am=c.getSystemService(AlarmManager.class);
  ZonedDateTime now=ZonedDateTime.now();
  String today=now.toLocalDate().toString(),tomorrow=now.toLocalDate().plusDays(1).toString();
  PendingIntent legacy=PendingIntent.getBroadcast(c,0,new Intent(c,Daily.class).setAction("daily"),PendingIntent.FLAG_NO_CREATE|PendingIntent.FLAG_IMMUTABLE);
  if(legacy!=null)am.cancel(legacy);
  if(!p.getBoolean("enabled",false)||!allowed(c)){
   cancelDay(c,today);cancelDay(c,tomorrow);nm(c).cancelAll();return;
  }
  boolean answered=log(c).has(today);
  ZonedDateTime next=Plan.next(now,LocalTime.parse(p.getString("time","22:00")),answered);
  // Separate alarm identities keep delayed delivery alive when tomorrow is queued.
  am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,next.toInstant().toEpochMilli(),
    alarm(c,next.toLocalDate().toString(),FLAGS));
  if(answered)cancelDay(c,today);
  if(next.toLocalDate().equals(now.toLocalDate()))cancelDay(c,tomorrow);
 }
 static void answer(Context c,String day,Object value,boolean fromNotice)throws JSONException{
  LocalDate date=LocalDate.parse(day);
  String before=db(c).getString("log","{}");
  JSONObject log=log(c);
  if(Plan.accept(log.has(day),fromNotice,date,LocalDate.now())){
   if(value instanceof Boolean)log.put(day,value);else log.remove(day);
   if(!db(c).edit().putString("log",log.toString()).commit()){
    db(c).edit().putString("log",before).commit();
    throw new JSONException("write");
   }
  }
  nm(c).cancel(day,1);
 }
 static PendingIntent choice(Context c,String day,boolean yes){
  return PendingIntent.getBroadcast(c,0,new Intent(c,Daily.class).setAction(day+yes).putExtra("date",day).putExtra("yes",yes),FLAGS);
 }
 static void show(Context c,String day)throws Exception{
  JSONObject log=log(c);
  if(log.has(day)||!allowed(c)||!db(c).getBoolean("enabled",false))return;
  int n=0;
  LocalDate d=LocalDate.parse(day);
  while(log.optBoolean(d.minusDays(n+1).toString()))n++;
  JSONObject copy;
  try(java.io.BufferedReader reader=new java.io.BufferedReader(new java.io.InputStreamReader(c.getAssets().open("notifications.json"),"UTF-8"))){
   StringBuilder b=new StringBuilder();
   for(String line;(line=reader.readLine())!=null;)b.append(line);
   copy=new JSONObject(b.toString());
  }
  String body=copy.optString(String.valueOf(n),copy.getString("default"))+"\n"+copy.getString("question");
  PendingIntent open=PendingIntent.getActivity(c,0,new Intent(c,Main.class).setAction(day).putExtra("date",day),FLAGS);
  nm(c).notify(day,1,new Notification.Builder(c,CHANNEL)
   .setSmallIcon(R.drawable.fire).setContentTitle("NEO α ｜ 連続"+n+"日")
   .setContentText(copy.getString("question")).setStyle(new Notification.BigTextStyle().bigText(body))
   .setContentIntent(open).setAutoCancel(true)
   .addAction(0,"はい",choice(c,day,true)).addAction(0,"いいえ",choice(c,day,false)).build());
 }
 public void onReceive(Context c,Intent i){
  try{
   String day=i.getStringExtra("date");
   if(i.hasExtra("yes")){answer(c,day,i.getBooleanExtra("yes",false),true);return;}
   if(("daily."+day).equals(i.getAction())&&day!=null&&!LocalDate.parse(day).isAfter(LocalDate.now()))show(c,day);
  }catch(Exception e){db(c).edit().putBoolean("failed",true).apply();}
  finally{
   try{schedule(c);}catch(Exception e){db(c).edit().putBoolean("failed",true).apply();}
  }
 }
}
