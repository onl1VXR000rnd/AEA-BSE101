//+------------------------------------------------------------------+
//| Theme.mqh                                                         |
//| Flat institutional palette and type tokens for the HUD            |
//+------------------------------------------------------------------+
#ifndef ASG_THEME_MQH
#define ASG_THEME_MQH

#include "../Core/Enums.mqh"

class CTheme
  {
public:
   static color            Bg(void)             { return C'5,5,8'; }
   static color            Surface(void)        { return C'11,12,17'; }
   static color            Control(void)        { return C'18,20,27'; }
   static color            ControlHover(void)   { return C'23,26,35'; }
   static color            EditBg(void)         { return C'13,14,19'; }
   static color            TextPrimary(void)    { return C'244,245,247'; }
   static color            TextSecondary(void)  { return C'176,180,186'; }
   static color            TextMuted(void)      { return C'124,130,140'; }
   static color            TextDim(void)        { return C'86,92,102'; }
   static color            Accent(void)         { return C'0,196,180'; }
   static color            AccentHover(void)    { return C'42,219,204'; }
   static color            OnAccent(void)       { return C'5,5,8'; }
   static color            Bull(void)           { return C'28,184,122'; }
   static color            Bear(void)           { return C'232,72,72'; }
   static color            Risk(void)           { return C'232,72,72'; }
   static color            Warning(void)        { return C'232,168,56'; }
   static color            Info(void)           { return C'92,156,230'; }
   static color            Border(void)         { return C'36,40,48'; }
   static color            BorderStrong(void)   { return C'62,68,80'; }
   static color            DisabledText(void)   { return C'86,92,102'; }
   static color            DisabledBg(void)     { return C'11,12,17'; }
   static color            HeaderBg(void)       { return C'8,9,13'; }
   static color            TabsBg(void)         { return C'13,14,19'; }
   static color            StatusBg(void)       { return C'11,12,17'; }
   static color            Smc(void)            { return C'183,148,255'; }

   static string           FontUi(void)         { return "Segoe UI"; }
   static string           FontMono(void)       { return "Consolas"; }

   static int              FontTitle(void)      { return 9; }
   static int              FontBody(void)       { return 8; }
   static int              FontButton(void)     { return 8; }
   static int              FontSmall(void)      { return 7; }
   static int              FontMicro(void)      { return 7; }
   static int              FontLog(void)        { return 7; }
   static int              FontSection(void)    { return 7; }

   static color            StateColor(const ENUM_ASG_ENGINE_STATE state)
     {
      if(state == ASG_ENGINE_RUNNING)
         return Bull();
      if(state == ASG_ENGINE_WARMING_UP || state == ASG_ENGINE_DATA_WAIT)
         return Warning();
      if(state == ASG_ENGINE_NEWS_PAUSE)
         return Risk();
      if(state == ASG_ENGINE_ERROR)
         return Bear();
      return TextMuted();
     }

   static color            LogLevelColor(const ENUM_ASG_LOG_LEVEL level)
     {
      if(level == ASG_LOG_SIGNAL)
         return Accent();
      if(level == ASG_LOG_REJECT)
         return Risk();
      if(level == ASG_LOG_WARN)
         return Warning();
      if(level == ASG_LOG_ERROR)
         return Bear();
      if(level == ASG_LOG_DEBUG)
         return TextDim();
      return TextSecondary();
     }
  };

#endif // ASG_THEME_MQH
