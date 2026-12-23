//+------------------------------------------------------------------+
//| CalendarExporter.mqh                                              |
//| Export calendar events to Common\Files for tester replay          |
//+------------------------------------------------------------------+
#ifndef ASG_CALENDAR_EXPORTER_MQH
#define ASG_CALENDAR_EXPORTER_MQH

#include "../Core/Defines.mqh"
#include "../Core/Logger.mqh"

class CCalendarExporter
  {
public:
   static int              Export(const string currencies, const int days_ahead,
                                  const int server_offset_seconds, CLogger *logger)
     {
      FolderCreate(ASG_CALENDAR_FOLDER, FILE_COMMON);
      string path = ASG_CALENDAR_FOLDER + "\\" + ASG_CALENDAR_FILE;
      int handle = FileOpen(path, FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON);
      if(handle == INVALID_HANDLE)
        {
         if(logger != NULL)
            logger->Warn(StringFormat("Calendar export failed, code %d", GetLastError()));
         return 0;
        }
      datetime utc_now = TimeGMT();
      datetime from_api = utc_now - (datetime)(ASG_MACRO_LOOKBACK_DAYS * 86400) +
                          (datetime)server_offset_seconds;
      datetime to_api = utc_now + (datetime)(days_ahead * 86400) + (datetime)server_offset_seconds;
      FileWriteString(handle, "utc_time,currency,importance,event,impact\r\n");

      string list[];
      int count = 0;
      if(StringLen(currencies) > 0)
         count = StringSplit(currencies, ',', list);
      int rows = 0;
      for(int c = 0; c < count; c++)
        {
         string currency = list[c];
         StringTrimLeft(currency);
         StringTrimRight(currency);
         StringToUpper(currency);
         if(StringLen(currency) == 0)
            continue;
         MqlCalendarValue values[];
         if(!CalendarValueHistory(values, from_api, to_api, NULL, currency))
            continue;
         for(int i = 0; i < ArraySize(values); i++)
           {
            MqlCalendarEvent event;
            if(!CalendarEventById(values[i].event_id, event))
               continue;
            int importance = 1;
            if(event.importance == CALENDAR_IMPORTANCE_MODERATE)
               importance = 2;
            else if(event.importance == CALENDAR_IMPORTANCE_HIGH)
               importance = 3;
            if(importance < 2)
               continue;
            int impact = 0;
            if(values[i].impact_type == CALENDAR_IMPACT_POSITIVE)
               impact = 1;
            else if(values[i].impact_type == CALENDAR_IMPACT_NEGATIVE)
               impact = -1;
            datetime utc_time = values[i].time - (datetime)server_offset_seconds;
            string name = event.name;
            StringReplace(name, ",", " ");
            FileWriteString(handle, TimeToString(utc_time, TIME_DATE | TIME_MINUTES | TIME_SECONDS) +
                            "," + currency + "," + IntegerToString(importance) + "," + name + "," +
                            IntegerToString(impact) + "\r\n");
            rows++;
           }
        }
      FileFlush(handle);
      FileClose(handle);
      if(logger != NULL)
         logger->Info(StringFormat("Calendar exported: %d event(s)", rows));
      return rows;
     }
  };

#endif // ASG_CALENDAR_EXPORTER_MQH
