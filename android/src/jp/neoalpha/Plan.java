package jp.neoalpha;
import java.time.*;

final class Plan {
 static ZonedDateTime next(ZonedDateTime now,LocalTime time,boolean answered){
  LocalDate date=now.toLocalDate();
  if(answered||!date.atTime(time).atZone(now.getZone()).isAfter(now))date=date.plusDays(1);
  return date.atTime(time).atZone(now.getZone());
 }
 static boolean accept(boolean answered,boolean fromNotification,LocalDate day,LocalDate today){
  return !day.isAfter(today)&&(!fromNotification||!answered);
 }
}
