package jp.neoalpha;
import java.time.*;
public class PlanTest {
 public static void main(String[] args){
  ZonedDateTime now=ZonedDateTime.parse("2026-12-31T21:00:00+09:00");
  LocalTime time=LocalTime.of(22,0);
  assert Plan.next(now,time,false).equals(now.plusHours(1));
  assert Plan.next(now,time,true).equals(now.plusDays(1).plusHours(1));
  assert Plan.next(now.plusMinutes(61),time,false).equals(now.plusDays(1).plusHours(1));
  LocalDate today=now.toLocalDate();
  assert !Plan.accept(true,true,today,today);
  assert Plan.accept(true,false,today,today);
  assert Plan.accept(false,true,today.minusDays(1),today);
  assert !Plan.accept(false,false,today.plusDays(1),today);
 }
}
