//+------------------------------------------------------------------+
//| CalendarSource.mqh                                                |
//| High-impact economic events: live calendar or tester CSV file     |
//+------------------------------------------------------------------+
#ifndef ASG_CALENDAR_SOURCE_MQH
#define ASG_CALENDAR_SOURCE_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"
#include "../Config/ProfilePresets.mqh"
#include "../Config/StylePresets.mqh"
#include "../Filter/FilterBase.mqh"

struct SCalendarEvent
  {
   datetime                utc_time;
   string                  currency;
   string                  name;
   int                     importance;
   int                     impact;
  };

class CCalendarSource
  {
private:
   SCalendarEvent          m_events[];
   datetime                m_last_refresh;
   string                  m_currencies[12];
   int                     m_currency_count;
   bool                    m_available;
   bool                    m_loaded;

   void                    AddCurrency(const string currency)
     {
      if(StringLen(currency) < 3 || m_currency_count >= 12)
         return;
      for(int i = 0; i < m_currency_count; i++)
         if(m_currencies[i] == currency)
            return;
      m_currencies[m_currency_count] = currency;
      m_currency_count++;
     }

   void                    BuildCurrencies(const string canonical, const ENUM_ASG_SYMBOL_CLASS symbol_class)
     {
      m_currency_count = 0;
      string majors[];
      int major_count = StringSplit(ASG_MACRO_MAJORS, ',', majors);
      for(int i = 0; i < major_count; i++)
        {
         StringTrimLeft(majors[i]);
         StringTrimRight(majors[i]);
         AddCurrency(majors[i]);
        }
      string clean = canonical;
      StringToUpper(clean);
      if(symbol_class == ASG_CLASS_METAL || symbol_class == ASG_CLASS_INDEX ||
         symbol_class == ASG_CLASS_CRYPTO)
        {
         AddCurrency("USD");
         return;
        }
      if(StringLen(clean) >= 6)
        {
         AddCurrency(StringSubstr(clean, 0, 3));
         AddCurrency(StringSubstr(clean, 3, 3));
        }
     }

   bool                    IsRelevant(const string currency) const
     {
      for(int i = 0; i < m_currency_count; i++)
        {
         if(m_currencies[i] == currency)
            return true;
        }
      return false;
     }

   void                    AddEvent(const datetime utc_time, const string currency,
                                    const string name, const int importance, const int impact)
     {
      if(StringLen(currency) == 0 || !IsRelevant(currency))
         return;
      int count = ArraySize(m_events);
      ArrayResize(m_events, count + 1);
      m_events[count].utc_time = utc_time;
      m_events[count].currency = currency;
      m_events[count].name = name;
      m_events[count].importance = importance;
      m_events[count].impact = impact;
     }

   bool                    LoadCsv(const datetime utc_now)
     {
      string path = ASG_CALENDAR_FOLDER + "\\" + ASG_CALENDAR_FILE;
      if(!FileIsExist(path, FILE_COMMON))
         return false;
      int handle = FileOpen(path, FILE_READ | FILE_TXT | FILE_ANSI | FILE_COMMON |
                            FILE_SHARE_READ | FILE_SHARE_WRITE);
      if(handle == INVALID_HANDLE)
         return false;
      datetime from = utc_now - (datetime)(ASG_MACRO_LOOKBACK_DAYS * 86400);
      datetime to = utc_now + 3 * 86400;
      bool first = true;
      while(!FileIsEnding(handle))
        {
         string line = FileReadString(handle);
         StringTrimLeft(line);
         StringTrimRight(line);
         if(StringLen(line) == 0)
            continue;
         if(first)
           {
            first = false;
            if(StringFind(line, "utc_time") >= 0)
               continue;
           }
         string parts[];
         int fields = StringSplit(line, ',', parts);
         if(fields < 4)
            continue;
         datetime event_time = StringToTime(parts[0]);
         if(event_time < from || event_time > to)
            continue;
         string currency = parts[1];
         StringToUpper(currency);
         int impact = 0;
         if(fields >= 5)
            impact = (int)StringToInteger(parts[4]);
         AddEvent(event_time, currency, parts[3], (int)StringToInteger(parts[2]), impact);
        }
      FileClose(handle);
      return true;
     }

   bool                    LoadLive(const datetime utc_now, const int server_offset_seconds)
     {
      datetime from_api = utc_now - (datetime)(ASG_MACRO_LOOKBACK_DAYS * 86400) +
                          (datetime)server_offset_seconds;
      datetime to_api = utc_now + 3 * 86400 + (datetime)server_offset_seconds;
      int added = 0;
      bool any_success = false;
      for(int c = 0; c < m_currency_count; c++)
        {
         MqlCalendarValue values[];
         ResetLastError();
         if(!CalendarValueHistory(values, from_api, to_api, NULL, m_currencies[c]))
            continue;
         any_success = true;
         for(int i = 0; i < ArraySize(values); i++)
           {
            MqlCalendarEvent event;
            if(!CalendarEventById(values[i].event_id, event))
               continue;
            int importance = 0;
            if(event.importance == CALENDAR_IMPORTANCE_HIGH)
               importance = 3;
            else if(event.importance == CALENDAR_IMPORTANCE_MODERATE)
               importance = 2;
            if(importance == 0)
               continue;
            MqlCalendarCountry country;
            string currency = m_currencies[c];
            if(CalendarCountryById(event.country_id, country) && StringLen(country.currency) > 0)
               currency = country.currency;
            datetime utc_time = values[i].time - (datetime)server_offset_seconds;
            int impact = 0;
            if((int)values[i].impact_type > 0)
               impact = 1;
            else if((int)values[i].impact_type < 0)
               impact = -1;
            AddEvent(utc_time, currency, event.name, importance, impact);
            added++;
           }
        }
      return any_success;
     }

public:
                        CCalendarSource(void)
     {
      m_last_refresh = 0;
      m_available = false;
      m_loaded = false;
      m_currency_count = 0;
      ArrayResize(m_events, 0);
     }

   void                    Reset(void)
     {
      ArrayResize(m_events, 0);
      m_last_refresh = 0;
      m_available = false;
      m_loaded = false;
     }

   bool                    Refresh(const string canonical, const ENUM_ASG_SYMBOL_CLASS symbol_class,
                                   const datetime utc_now, const int server_offset_seconds,
                                   const bool force)
     {
      if(!force && m_loaded && (utc_now - m_last_refresh) < 300)
         return m_available;
      ArrayResize(m_events, 0);
      BuildCurrencies(canonical, symbol_class);
      bool ok = false;
      if(MQLInfoInteger(MQL_TESTER))
         ok = LoadCsv(utc_now);
      else
        {
         ok = LoadLive(utc_now, server_offset_seconds);
         if(!ok)
            ok = LoadCsv(utc_now);
        }
      m_available = ok;
      m_loaded = true;
      m_last_refresh = utc_now;
      return m_available;
     }

   int                     EventCount(void) const { return ArraySize(m_events); }

   int                     CopyEvents(SCalendarEvent &out[]) const
     {
      int count = ArraySize(m_events);
      ArrayResize(out, count);
      for(int i = 0; i < count; i++)
         out[i] = m_events[i];
      return count;
     }

   bool                    IsBlocked(const ENUM_ASG_PROFILE profile, const ENUM_ASG_STYLE style,
                                     const datetime utc_now, bool &news_risk) const
     {
      news_risk = false;
      if(!m_loaded)
         return false;
      SProfileRules rules = CProfilePresets::Get(profile);
      int before = rules.news_guard_before_min;
      int after = rules.news_guard_after_min;
      int risk_before = rules.news_risk_before_min;
      int risk_after = rules.news_risk_after_min;
      bool warning_only = (style == ASG_STYLE_SWING || style == ASG_STYLE_POSITION);
      bool tag_risk = warning_only || profile != ASG_PROFILE_STANDARD;
      bool blocked = false;
      for(int i = 0; i < ArraySize(m_events); i++)
        {
         if(m_events[i].importance < 3)
            continue;
         long delta = (long)m_events[i].utc_time - (long)utc_now;
         bool in_block = (delta >= -(long)after * 60 && delta <= (long)before * 60);
         bool in_risk = (delta >= -(long)risk_after * 60 && delta <= (long)risk_before * 60);
         if(in_risk && tag_risk)
            news_risk = true;
         if(in_block && !warning_only)
           {
            blocked = true;
            news_risk = true;
           }
        }
      return blocked;
     }

   bool                    NextEvent(const datetime utc_now, SCalendarEvent &event,
                                     int &seconds_until) const
     {
      int best = -1;
      long best_delta = 0;
      for(int i = 0; i < ArraySize(m_events); i++)
        {
         long delta = (long)m_events[i].utc_time - (long)utc_now;
         if(delta < 0)
            continue;
         if(best < 0 || delta < best_delta)
           {
            best = i;
            best_delta = delta;
           }
        }
      if(best < 0)
         return false;
      event = m_events[best];
      seconds_until = (int)best_delta;
      return true;
     }

   bool                    Available(void) const { return m_available; }
  };

#endif // ASG_CALENDAR_SOURCE_MQH
