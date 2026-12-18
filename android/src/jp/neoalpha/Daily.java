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
 static void schedule(Context c)throws JSONException{
  SharedPreferences p=db(c);
  AlarmManager am=c.getSystemService(AlarmManager.class);
  Intent alarm=new Intent(c,Daily.class).setAction("daily");
  am.cancel(PendingIntent.getBroadcast(c,0,alarm,FLAGS));
  if(!p.getBoolean("enabled",false)||!allowed(c)){nm(c).cancelAll();return;}
  ZonedDateTime now=ZonedDateTime.now();
  ZonedDateTime next=now.toLocalDate().atTime(LocalTime.parse(p.getString("time","22:00"))).atZone(now.getZone());
  if(!next.isAfter(now)||log(c).has(next.toLocalDate().toString()))next=next.plusDays(1);
  alarm.putExtra("date",next.toLocalDate().toString());
  am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,next.toInstant().toEpochMilli(),PendingIntent.getBroadcast(c,0,alarm,FLAGS));
 }
 static void answer(Context c,String day,Object value,boolean fromNotice)throws JSONException{
  LocalDate date=LocalDate.parse(day);
  if(date.isAfter(LocalDate.now()))return;
  JSONObject log=log(c);
  if(!fromNotice||!log.has(day)){
   if(value instanceof Boolean)log.put(day,value);else log.remove(day);
   if(!db(c).edit().putString("log",log.toString()).commit())throw new JSONException("write");
  }
  nm(c).cancel(day,1);
  schedule(c);
 }
 static PendingIntent choice(Context c,String day,boolean yes){
  return PendingIntent.getBroadcast(c,0,new Intent(c,Daily.class).setAction(day+yes).putExtra("date",day).putExtra("yes",yes),FLAGS);
 }
 static void show(Context c,String day)throws JSONException{
  JSONObject log=log(c);
  if(log.has(day)||!allowed(c)||!db(c).getBoolean("enabled",false))return;
  int n=0;
  LocalDate d=LocalDate.parse(day);
  while(log.optBoolean(d.minusDays(n+1).toString()))n++;
  String lead=n==29?"覚醒まで、あと一日。":n==90?"第二の覚醒まで、あと一日。":n==120?"限界を超えるまで、あと一日。":n==364?"伝説まで、あと一日。":"意志は、力になる。";
  String body=lead+"\n今日も己に勝ったか？";
  PendingIntent open=PendingIntent.getActivity(c,0,new Intent(c,Main.class).setAction(day).putExtra("date",day),FLAGS);
  nm(c).notify(day,1,new Notification.Builder(c,CHANNEL)
   .setSmallIcon(R.drawable.fire).setContentTitle("NEO α ｜ 連続"+n+"日")
   .setContentText("今日も己に勝ったか？").setStyle(new Notification.BigTextStyle().bigText(body))
   .setContentIntent(open).setAutoCancel(true)
   .addAction(0,"はい",choice(c,day,true)).addAction(0,"いいえ",choice(c,day,false)).build());
 }
 public void onReceive(Context c,Intent i){
  try{
   String day=i.getStringExtra("date");
   if(i.hasExtra("yes")){answer(c,day,i.getBooleanExtra("yes",false),true);return;}
   if("daily".equals(i.getAction())&&day!=null&&!LocalDate.parse(day).isAfter(LocalDate.now()))show(c,day);
   schedule(c);
  }catch(Exception e){db(c).edit().putBoolean("failed",true).apply();}
 }
}
