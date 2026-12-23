//+------------------------------------------------------------------+
//| AlertManager.mqh                                                  |
//| Alert routing: popup, sound and push with per-kind channel masks  |
//+------------------------------------------------------------------+
#ifndef ASG_ALERT_MANAGER_MQH
#define ASG_ALERT_MANAGER_MQH

#include "../Core/Defines.mqh"
#include "../Core/Enums.mqh"
#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"

class CAlertManager
  {
private:
   CLogger                *m_logger;
   bool                    m_initialized;
   bool                    m_tester;
   bool                    m_sound_on;
   bool                    m_push_on;
   int                     m_grade_masks[4];
   int                     m_kind_masks[ASG_ALERT_KIND_COUNT];
   datetime                m_last_sound;
   string                  m_seen_keys[ASG_ALERT_DEDUPE_RING];
   datetime                m_seen_times[ASG_ALERT_DEDUPE_RING];
   int                     m_seen_count;
   int                     m_seen_next;
   string                  m_push_lines[ASG_ALERT_PUSH_MAX_LINES];
   int                     m_push_count;
   datetime                m_push_started;

   int                     MaskFor(const ENUM_ASG_ALERT_KIND kind, const ENUM_ASG_GRADE grade) const
     {
      int index = (int)kind;
      if(index < 0 || index >= ASG_ALERT_KIND_COUNT)
         return 0;
      if(kind == ASG_ALERT_KIND_SIGNAL)
        {
         int g = (int)grade;
         if(g < 0 || g >= 4)
            return 0;
         return m_grade_masks[g];
        }
      return m_kind_masks[index];
     }

   bool                    Seen(const string key) const
     {
      if(StringLen(key) == 0)
         return false;
      for(int i = 0; i < m_seen_count; i++)
        {
         if(m_seen_keys[i] == key)
            return true;
        }
      return false;
     }

   void                    Remember(const string key)
     {
      if(StringLen(key) == 0)
         return;
      if(m_seen_count < ASG_ALERT_DEDUPE_RING)
        {
         m_seen_keys[m_seen_count] = key;
         m_seen_times[m_seen_count] = TimeLocal();
         m_seen_count++;
         return;
        }
      m_seen_keys[m_seen_next] = key;
      m_seen_times[m_seen_next] = TimeLocal();
      m_seen_next = (m_seen_next + 1) % ASG_ALERT_DEDUPE_RING;
     }

   void                    PlayAlertSound(const ENUM_ASG_ALERT_KIND kind)
     {
      if(!m_sound_on || m_tester)
         return;
      datetime now = TimeLocal();
      if(m_last_sound > 0 && now - m_last_sound < ASG_ALERT_SOUND_MIN_GAP_SEC)
         return;
      m_last_sound = now;
      string file = (kind == ASG_ALERT_KIND_EXIT) ? "ok.wav" : "alert.wav";
      if(!PlaySound(file))
         PlaySound("alert2.wav");
     }

   void                    FlushPush(void)
     {
      if(m_push_count <= 0)
         return;
      string message = "";
      for(int i = 0; i < m_push_count; i++)
        {
         if(i > 0)
            message += "\n";
         message += m_push_lines[i];
        }
      if(StringLen(message) > ASG_ALERT_PUSH_MAX_CHARS)
         message = StringSubstr(message, 0, ASG_ALERT_PUSH_MAX_CHARS);
      if(!m_tester && m_push_on)
        {
         if(!SendNotification(message) && m_logger != NULL)
            m_logger.Debug("Push notification failed, code " + IntegerToString(GetLastError()));
        }
      m_push_count = 0;
      m_push_started = 0;
     }

public:
   CAlertManager(void)
     {
      m_logger = NULL;
      m_initialized = false;
      m_tester = false;
      m_sound_on = true;
      m_push_on = true;
      m_last_sound = 0;
      m_seen_count = 0;
      m_seen_next = 0;
      m_push_count = 0;
      m_push_started = 0;
      for(int i = 0; i < 4; i++)
         m_grade_masks[i] = 0;
      for(int i = 0; i < ASG_ALERT_KIND_COUNT; i++)
         m_kind_masks[i] = 0;
     }

   void                    Init(CLogger *logger, const SAsgConfig &config)
     {
      m_logger = logger;
      m_tester = (MQLInfoInteger(MQL_TESTER) != 0);
      m_grade_masks[(int)ASG_GRADE_A] = config.alert_grade_a;
      m_grade_masks[(int)ASG_GRADE_B] = config.alert_grade_b;
      m_grade_masks[(int)ASG_GRADE_C] = config.alert_grade_c;
      m_kind_masks[ASG_ALERT_KIND_SETUP] = config.alert_setup;
      m_kind_masks[ASG_ALERT_KIND_EXIT] = config.alert_exit;
      m_kind_masks[ASG_ALERT_KIND_NEWS] = config.alert_news;
      m_kind_masks[ASG_ALERT_KIND_ROLLOVER] = config.alert_rollover;
      m_kind_masks[ASG_ALERT_KIND_DATA] = config.alert_data;
      m_initialized = true;
     }

   void                    SetSound(const bool enabled)
     {
      m_sound_on = enabled;
      if(!m_sound_on && m_push_count > 0)
         FlushPush();
     }

   void                    SetPush(const bool enabled)
     {
      m_push_on = enabled;
      if(!m_push_on && m_push_count > 0)
        {
         m_push_count = 0;
         m_push_started = 0;
        }
     }

   bool                    SoundEnabled(void) const { return m_sound_on; }
   bool                    PushEnabled(void) const { return m_push_on; }

   bool                    Notify(const ENUM_ASG_ALERT_KIND kind, const ENUM_ASG_GRADE grade,
                                  const string key, const string title, const string message,
                                  const bool batch_push)
     {
      if(!m_initialized)
         return false;
      int mask = MaskFor(kind, grade);
      if(mask == 0)
         return false;
      if(Seen(key))
         return false;
      Remember(key);

      string line = (StringLen(title) > 0) ? (title + " " + message) : message;
      bool popup = ((mask & ASG_ALERT_POPUP) != 0);
      bool sound = ((mask & ASG_ALERT_SOUND) != 0);
      bool push = ((mask & ASG_ALERT_PUSH) != 0);

      if(popup && !m_tester)
         Alert(line);
      if(sound)
         PlayAlertSound(kind);
      if(push && m_push_on && !m_tester)
        {
         if(batch_push)
           {
            if(m_push_count >= ASG_ALERT_PUSH_MAX_LINES)
               FlushPush();
            if(m_push_count == 0)
               m_push_started = TimeLocal();
            m_push_lines[m_push_count] = message;
            m_push_count++;
           }
         else
            SendNotification(StringSubstr(line, 0, ASG_ALERT_PUSH_MAX_CHARS));
        }
      if(m_logger != NULL)
         m_logger.Debug(StringFormat("Alert kind %d mask %d: %s", (int)kind, mask, line));
      return true;
     }

   void                    OnTick(void)
     {
      if(m_push_count <= 0)
         return;
      datetime now = TimeLocal();
      if(m_push_started == 0 || now - m_push_started >= ASG_ALERT_PUSH_BATCH_SEC)
         FlushPush();
     }

   void                    Flush(void)
     {
      FlushPush();
     }
  };

#endif // ASG_ALERT_MANAGER_MQH
