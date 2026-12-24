//+------------------------------------------------------------------+
//| TimeService.mqh                                                   |
//| Broker clock detection, DST-aware UTC conversion and sessions     |
//+------------------------------------------------------------------+
#ifndef ASG_TIME_SERVICE_MQH
#define ASG_TIME_SERVICE_MQH

#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"

class CTimeService
  {
private:
   ENUM_ASG_TIME_RULE      m_rule;
   double                  m_base_offset_hours;
   bool                    m_rule_unsure;
   bool                    m_detected_from_history;
   string                  m_warning;
   CLogger                 *m_logger;

   static int              DaysInMonth(const int year, const int month)
     {
      int days[12] = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31};
      if(month < 1 || month > 12)
         return 30;
      if(month == 2)
        {
         bool leap = ((year % 4 == 0 && year % 100 != 0) || (year % 400 == 0));
         if(leap)
            return 29;
        }
      return days[month - 1];
     }

   static datetime         MonthFirstUtc(const int year, const int month)
     {
      MqlDateTime parts;
      parts.year = year;
      parts.mon = month;
      parts.day = 1;
      parts.hour = 0;
      parts.min = 0;
      parts.sec = 0;
      parts.day_of_week = 0;
      parts.day_of_year = 0;
      return StructToTime(parts);
     }

   static datetime         NthSundayUtc(const int year, const int month, const int nth, const int hour_utc)
     {
      datetime first = MonthFirstUtc(year, month);
      MqlDateTime parts;
      TimeToStruct(first, parts);
      int shift = (7 - parts.day_of_week) % 7;
      int day = 1 + shift + 7 * (nth - 1);
      return first + (datetime)((long)(day - 1) * ASG_SECONDS_DAY + (long)hour_utc * ASG_SECONDS_HOUR);
     }

   static datetime         LastSundayUtc(const int year, const int month, const int hour_utc)
     {
      datetime first = MonthFirstUtc(year, month);
      MqlDateTime parts;
      TimeToStruct(first, parts);
      int shift = (7 - parts.day_of_week) % 7;
      int day = 1 + shift;
      int limit = DaysInMonth(year, month);
      while(day + 7 <= limit)
         day += 7;
      return first + (datetime)((long)(day - 1) * ASG_SECONDS_DAY + (long)hour_utc * ASG_SECONDS_HOUR);
     }

   static bool             IsUsDstActive(const datetime utc_time)
     {
      MqlDateTime parts;
      TimeToStruct(utc_time, parts);
      int year = parts.year;
      int month = parts.mon;
      if(month < 3 || month > 11)
         return false;
      if(month > 3 && month < 11)
         return true;
      if(month == 3)
         return (utc_time >= NthSundayUtc(year, 3, 2, 7));
      return (utc_time < NthSundayUtc(year, 11, 1, 6));
     }

   static bool             IsEuDstActive(const datetime utc_time)
     {
      MqlDateTime parts;
      TimeToStruct(utc_time, parts);
      int year = parts.year;
      int month = parts.mon;
      if(month < 3 || month > 10)
         return false;
      if(month > 3 && month < 10)
         return true;
      if(month == 3)
         return (utc_time >= LastSundayUtc(year, 3, 1));
      return (utc_time < LastSundayUtc(year, 10, 1));
     }

   static int              RuleShiftSeconds(const ENUM_ASG_TIME_RULE rule, const datetime utc_time)
     {
      if(rule == ASG_TIME_US_DST)
         return IsUsDstActive(utc_time) ? ASG_SECONDS_HOUR : 0;
      if(rule == ASG_TIME_EU_DST)
         return IsEuDstActive(utc_time) ? ASG_SECONDS_HOUR : 0;
      return 0;
     }

public:
   static int              NewYorkOffsetSeconds(const datetime utc_time)
     {
      return -5 * ASG_SECONDS_HOUR + (IsUsDstActive(utc_time) ? ASG_SECONDS_HOUR : 0);
     }

   static int              LondonOffsetSeconds(const datetime utc_time)
     {
      return (IsEuDstActive(utc_time) ? ASG_SECONDS_HOUR : 0);
     }

private:

   static datetime         DayStartUtc(const datetime timestamp)
     {
      long seconds = (long)timestamp;
      long day_start = seconds - (seconds % ASG_SECONDS_DAY);
      return (datetime)day_start;
     }

   int                     BaseOffsetSeconds(void) const
     {
      return (int)MathRound(m_base_offset_hours * (double)ASG_SECONDS_HOUR);
     }

   static string           OffsetToText(const double hours)
     {
      int total_minutes = (int)MathRound(hours * 60.0);
      string sign = (total_minutes >= 0) ? "+" : "-";
      int absolute_minutes = (total_minutes >= 0) ? total_minutes : -total_minutes;
      if(absolute_minutes % 60 == 0)
         return "UTC" + sign + IntegerToString(absolute_minutes / 60);
      return StringFormat("UTC%s%d:%02d", sign, absolute_minutes / 60, absolute_minutes % 60);
     }

   static long             AbsoluteDiff(const datetime first, const datetime second)
     {
      long difference = (long)first - (long)second;
      return (difference >= 0) ? difference : -difference;
     }

   int                     CountMatches(const ENUM_ASG_TIME_RULE rule, const int base_seconds,
                                        datetime &closes[]) const
     {
      int matches = 0;
      int total = ArraySize(closes);
      for(int index = 0; index < total; index++)
        {
         datetime guess_utc = closes[index] - (datetime)base_seconds;
         datetime utc_day = DayStartUtc(guess_utc);
         int ny_dst = IsUsDstActive(utc_day + 12 * ASG_SECONDS_HOUR) ? 1 : 0;
         datetime expected_utc_close = utc_day + (datetime)((22 - ny_dst) * ASG_SECONDS_HOUR);
         int shift = RuleShiftSeconds(rule, expected_utc_close);
         datetime expected_server = expected_utc_close + (datetime)(base_seconds + shift);
         if(AbsoluteDiff(expected_server, closes[index]) <= ASG_SERVER_CLOSE_TOLERANCE_SEC)
            matches++;
        }
      return matches;
     }

   void                    ApplyManualRule(const ENUM_ASG_TIME_RULE requested, const double base_hours)
     {
      double clamped = base_hours;
      if(clamped < (double)ASG_SERVER_OFFSET_MIN_HOURS)
         clamped = (double)ASG_SERVER_OFFSET_MIN_HOURS;
      if(clamped > (double)ASG_SERVER_OFFSET_MAX_HOURS)
         clamped = (double)ASG_SERVER_OFFSET_MAX_HOURS;

      m_rule = requested;
      if(requested == ASG_TIME_AUTO)
         m_rule = ASG_TIME_FIXED;
      m_base_offset_hours = clamped;
      m_rule_unsure = (m_rule == ASG_TIME_UNSURE);
      m_detected_from_history = false;
      m_warning = "";
      if(m_rule_unsure)
         m_warning = "Server time rule is marked UNSURE; verify the offset manually";
      if(m_logger != NULL)
         m_logger.Info(StringFormat("Server time rule manual: %s, base %s",
                                     RuleName(), OffsetToText(m_base_offset_hours)));
     }

   void                    ApplyLiveFallback(void)
     {
      m_rule = ASG_TIME_UNSURE;
      m_rule_unsure = true;
      m_detected_from_history = false;

      bool tester = (MQLInfoInteger(MQL_TESTER) != 0);
      long live_difference = (long)TimeTradeServer() - (long)TimeGMT();
      if(!tester && AbsoluteDiff(TimeTradeServer(), TimeGMT()) >= 300)
        {
         long rounded = (long)MathRound((double)live_difference / (double)ASG_SERVER_OFFSET_STEP_SEC) * ASG_SERVER_OFFSET_STEP_SEC;
         double hours = (double)rounded / (double)ASG_SECONDS_HOUR;
         if(hours < (double)ASG_SERVER_OFFSET_MIN_HOURS)
            hours = (double)ASG_SERVER_OFFSET_MIN_HOURS;
         if(hours > (double)ASG_SERVER_OFFSET_MAX_HOURS)
            hours = (double)ASG_SERVER_OFFSET_MAX_HOURS;
         m_base_offset_hours = hours;
         m_warning = StringFormat("Server DST rule not detected; live offset %s used (DST unverified)",
                                  OffsetToText(m_base_offset_hours));
        }
      else
        {
         m_base_offset_hours = 0.0;
         m_warning = "Server time rule could not be detected; set InpServerTimeRule and InpServerBaseOffset";
        }

      if(m_logger != NULL)
        {
         m_logger.Warn(m_warning);
         m_logger.Debug("Time fallback: live_difference=" + IntegerToString((long)live_difference) +
                         " seconds, tester=" + IntegerToString(tester ? 1 : 0));
        }
     }

   void                    DetectFromHistory(const string reference_symbol)
     {
      if(StringLen(reference_symbol) == 0)
        {
         ApplyLiveFallback();
         return;
        }

      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int copied = CopyRates(reference_symbol, PERIOD_H1, 0, ASG_H1_DETECTION_BARS, rates);
      if(copied < 200)
        {
         if(m_logger != NULL)
            m_logger.Debug(StringFormat("Time detection skipped: only %d H1 bars for %s",
                                         copied, reference_symbol));
         ApplyLiveFallback();
         return;
        }

      datetime closes[];
      ArrayResize(closes, 0);
      datetime last_close = 0;
      for(int index = copied - 1; index >= 1; index--)
        {
         long gap = (long)rates[index - 1].time - (long)rates[index].time;
         if(gap < 24 * ASG_SECONDS_HOUR || gap > 4 * ASG_SECONDS_DAY)
            continue;
         datetime close_time = rates[index].time + (datetime)ASG_SECONDS_HOUR;
         if(last_close > 0 && AbsoluteDiff(close_time, last_close) < 3 * ASG_SECONDS_DAY)
            continue;
         int count = ArraySize(closes);
         ArrayResize(closes, count + 1);
         closes[count] = close_time;
         last_close = close_time;
        }

      int samples = ArraySize(closes);
      int weeks_available = copied / (5 * 24);
      if(samples < 3 || weeks_available < 3)
        {
         if(m_logger != NULL)
            m_logger.Debug(StringFormat("Time detection skipped: samples=%d weeks=%d",
                                         samples, weeks_available));
         ApplyLiveFallback();
         return;
        }

      ENUM_ASG_TIME_RULE rules[3] = {ASG_TIME_FIXED, ASG_TIME_US_DST, ASG_TIME_EU_DST};
      int best_matches = 0;
      int best_base = 0;
      ENUM_ASG_TIME_RULE best_rule = ASG_TIME_FIXED;

      for(int rule_index = 0; rule_index < ArraySize(rules); rule_index++)
        {
         ENUM_ASG_TIME_RULE rule = rules[rule_index];
         for(int half_hours = ASG_SERVER_OFFSET_MIN_HOURS * 2;
             half_hours <= ASG_SERVER_OFFSET_MAX_HOURS * 2;
             half_hours++)
           {
            int candidate_base = half_hours * ASG_SERVER_OFFSET_STEP_SEC;
            int matches = CountMatches(rule, candidate_base, closes);
            if(matches > best_matches)
              {
               best_matches = matches;
               best_base = candidate_base;
               best_rule = rule;
              }
           }
        }

      if(best_matches < 3 || best_matches * 100 < samples * 80)
        {
         if(m_logger != NULL)
            m_logger.Debug(StringFormat("Time detection rejected: best=%d/%d", best_matches, samples));
         ApplyLiveFallback();
         return;
        }

      datetime last_guess_utc = closes[samples - 1] - (datetime)best_base;
      long last_utc_day = (long)DayStartUtc(last_guess_utc) + 12 * ASG_SECONDS_HOUR;
      int shift_at_last = RuleShiftSeconds(best_rule, (datetime)last_utc_day);
      int effective_last = best_base + shift_at_last;

      bool saw_dst = false;
      bool saw_standard = false;
      for(int index = 0; index < samples; index++)
        {
         datetime guess_utc = closes[index] - (datetime)best_base;
         datetime noon_utc = DayStartUtc(guess_utc) + 12 * ASG_SECONDS_HOUR;
         if(IsUsDstActive(noon_utc))
            saw_dst = true;
         else
            saw_standard = true;
        }

      m_base_offset_hours = (double)best_base / (double)ASG_SECONDS_HOUR;
      m_detected_from_history = true;
      m_rule_unsure = false;
      m_warning = "";

      if(!saw_dst || !saw_standard)
        {
         m_rule = ASG_TIME_UNSURE;
         m_rule_unsure = true;
         m_detected_from_history = false;
         m_base_offset_hours = (double)effective_last / (double)ASG_SECONDS_HOUR;
         m_warning = "History covers one season only; DST rule UNSURE, current offset used";
         if(m_logger != NULL)
            m_logger.Warn(m_warning);
         return;
        }

      m_rule = best_rule;
      if(m_logger != NULL)
        {
         m_logger.Info(StringFormat("Server time detected: %s, base %s, %d/%d closes matched",
                                     RuleName(), OffsetToText(m_base_offset_hours),
                                     best_matches, samples));
        }
     }

public:
                        CTimeService(void)
     {
      m_rule                  = ASG_TIME_UNSURE;
      m_base_offset_hours     = 0.0;
      m_rule_unsure           = true;
      m_detected_from_history = false;
      m_warning               = "";
      m_logger                = NULL;
     }

   bool                    Init(const ENUM_ASG_TIME_RULE requested_rule, const double base_offset_hours,
                               const string reference_symbol, CLogger *logger)
     {
      m_logger = logger;
      m_rule = ASG_TIME_FIXED;
      m_base_offset_hours = base_offset_hours;
      m_rule_unsure = false;
      m_detected_from_history = false;
      m_warning = "";

      if(requested_rule == ASG_TIME_AUTO)
         DetectFromHistory(reference_symbol);
      else
         ApplyManualRule(requested_rule, base_offset_hours);

      return true;
     }

   string                  RuleName(void) const
     {
      if(m_rule == ASG_TIME_FIXED)
         return "FIXED";
      if(m_rule == ASG_TIME_US_DST)
         return "US DST";
      if(m_rule == ASG_TIME_EU_DST)
         return "EU DST";
      return "UNSURE";
     }

   bool                    IsUnsure(void) const
     {
      return m_rule_unsure;
     }

   bool                    WasDetected(void) const
     {
      return m_detected_from_history;
     }

   string                  Warning(void) const
     {
      return m_warning;
     }

   double                  BaseOffsetHours(void) const
     {
      return m_base_offset_hours;
     }

   int                     OffsetSecondsAtUtc(const datetime utc_time) const
     {
      return BaseOffsetSeconds() + RuleShiftSeconds(m_rule, utc_time);
     }

   string                  OffsetTextAtUtc(const datetime utc_time) const
     {
      double hours = (double)OffsetSecondsAtUtc(utc_time) / (double)ASG_SECONDS_HOUR;
      return OffsetToText(hours);
     }

   datetime                ServerToUtc(const datetime server_time) const
     {
      datetime utc_time = server_time - (datetime)BaseOffsetSeconds();
      if(m_rule == ASG_TIME_US_DST || m_rule == ASG_TIME_EU_DST)
        {
         for(int iteration = 0; iteration < 2; iteration++)
           {
            int offset = BaseOffsetSeconds() + RuleShiftSeconds(m_rule, utc_time);
            utc_time = server_time - (datetime)offset;
           }
        }
      return utc_time;
     }

   datetime                UtcToServer(const datetime utc_time) const
     {
      int offset = BaseOffsetSeconds() + RuleShiftSeconds(m_rule, utc_time);
      return utc_time + (datetime)offset;
     }

   ENUM_ASG_SESSION        SessionAtUtc(const datetime utc_time) const
     {
      datetime day_start = DayStartUtc(utc_time);
      long time_of_day = (long)utc_time - (long)day_start;
      long ny_open = (long)ASG_NY_OPEN_HOUR * ASG_SECONDS_HOUR - (long)NewYorkOffsetSeconds(utc_time);
      long london_open = (long)ASG_LONDON_OPEN_HOUR * ASG_SECONDS_HOUR - (long)LondonOffsetSeconds(utc_time);
      long london_close = (long)ASG_LONDON_CLOSE_HOUR * ASG_SECONDS_HOUR - (long)LondonOffsetSeconds(utc_time);
      long ny_close = (long)ASG_NY_CLOSE_HOUR * ASG_SECONDS_HOUR - (long)NewYorkOffsetSeconds(utc_time);

      if(time_of_day < london_open)
         return ASG_SESSION_ASIA;
      if(time_of_day < ny_open)
         return ASG_SESSION_LONDON;
      if(time_of_day < london_close)
         return ASG_SESSION_OVERLAP;
      if(time_of_day < ny_close)
         return ASG_SESSION_NEW_YORK;
      return ASG_SESSION_ROLLOVER;
     }

   static string           SessionName(const ENUM_ASG_SESSION session)
     {
      if(session == ASG_SESSION_ASIA)
         return "ASIA";
      if(session == ASG_SESSION_LONDON)
         return "LONDON";
      if(session == ASG_SESSION_OVERLAP)
         return "OVERLAP";
      if(session == ASG_SESSION_NEW_YORK)
         return "NEW YORK";
      return "ROLLOVER";
     }

   bool                    IsMarketOpenAtUtc(const datetime utc_time) const
     {
      datetime new_york = utc_time + (datetime)NewYorkOffsetSeconds(utc_time);
      MqlDateTime parts;
      TimeToStruct(new_york, parts);
      if(parts.day_of_week == 0)
         return (parts.hour >= ASG_NY_CLOSE_HOUR);
      if(parts.day_of_week == 6)
         return false;
      if(parts.day_of_week == 5)
         return (parts.hour < ASG_NY_CLOSE_HOUR);
      return true;
     }

   bool                    IsRolloverRiskAtUtc(const datetime utc_time) const
     {
      if(!IsMarketOpenAtUtc(utc_time))
         return false;
      datetime new_york = utc_time + (datetime)NewYorkOffsetSeconds(utc_time);
      MqlDateTime parts;
      TimeToStruct(new_york, parts);
      int minutes = parts.hour * 60 + parts.min;
      int start = ASG_ROLLOVER_RISK_START_HOUR * 60 + ASG_ROLLOVER_RISK_START_MIN;
      int finish = ASG_ROLLOVER_RISK_END_HOUR * 60;
      return (minutes >= start && minutes < finish);
     }

   datetime                NextRolloverUtc(const datetime utc_time) const
     {
      int ny_offset = NewYorkOffsetSeconds(utc_time);
      datetime local_now = utc_time + (datetime)ny_offset;
      datetime local_day = local_now - (datetime)(((long)local_now) % ASG_SECONDS_DAY);
      datetime candidate_local = local_day + (datetime)(ASG_NY_CLOSE_HOUR * ASG_SECONDS_HOUR);
      if(candidate_local <= local_now)
         candidate_local += (datetime)ASG_SECONDS_DAY;

      for(int step = 0; step < 7; step++)
        {
         datetime local_midnight = candidate_local - (datetime)(((long)candidate_local) % ASG_SECONDS_DAY);
         MqlDateTime parts;
         TimeToStruct(local_midnight + (datetime)(12 * ASG_SECONDS_HOUR), parts);
         if(parts.day_of_week != 6)
            break;
         candidate_local += (datetime)ASG_SECONDS_DAY;
        }

      datetime utc_guess = candidate_local + (datetime)(-NewYorkOffsetSeconds(utc_time));
      for(int iteration = 0; iteration < 2; iteration++)
        {
         int offset = NewYorkOffsetSeconds(utc_guess);
         utc_guess = candidate_local - (datetime)offset;
        }
      if(utc_guess <= utc_time)
         utc_guess += (datetime)ASG_SECONDS_DAY;
      return utc_guess;
     }

   long                    SecondsToNextRollover(const datetime utc_time) const
     {
      long seconds = (long)NextRolloverUtc(utc_time) - (long)utc_time;
      return (seconds > 0) ? seconds : 0;
     }

   void                    FillSnapshot(const datetime server_now, STimeSnapshot &snapshot) const
     {
      datetime utc_now = ServerToUtc(server_now);
      snapshot.server_time           = server_now;
      snapshot.utc_time              = utc_now;
      snapshot.local_time            = TimeLocal();
      snapshot.wib_time              = utc_now + (datetime)(7 * ASG_SECONDS_HOUR);
      snapshot.rule                  = m_rule;
      snapshot.rule_unsure           = m_rule_unsure;
      snapshot.detected_from_history = m_detected_from_history;
      snapshot.base_offset_hours     = m_base_offset_hours;
      snapshot.offset_seconds_now    = OffsetSecondsAtUtc(utc_now);
      snapshot.session               = SessionAtUtc(utc_now);
      snapshot.market_open           = IsMarketOpenAtUtc(utc_now);
      snapshot.rollover_risk         = IsRolloverRiskAtUtc(utc_now);
      snapshot.seconds_to_rollover   = SecondsToNextRollover(utc_now);
      snapshot.warning               = m_warning;
     }
  };

#endif // ASG_TIME_SERVICE_MQH
