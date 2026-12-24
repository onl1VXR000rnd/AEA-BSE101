//+------------------------------------------------------------------+
//| Controls.mqh                                                      |
//| Native chart-object primitives used by the HUD shell              |
//+------------------------------------------------------------------+
#ifndef ASG_CONTROLS_MQH
#define ASG_CONTROLS_MQH

#include "../Core/Types.mqh"

class CUiControls
  {
private:
   static void             ApplyCommon(const long chart_id, const string name)
     {
      ObjectSetInteger(chart_id, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(chart_id, name, OBJPROP_BACK, false);
      ObjectSetInteger(chart_id, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(chart_id, name, OBJPROP_SELECTED, false);
      ObjectSetInteger(chart_id, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(chart_id, name, OBJPROP_ZORDER, 0);
     }

public:
   static bool             Exists(const long chart_id, const string name)
     {
      return (ObjectFind(chart_id, name) >= 0);
     }

   static bool             CreateRect(const long chart_id, const string name, const int x, const int y,
                                      const int width, const int height, const color background,
                                      const color border)
     {
      if(!Exists(chart_id, name))
        {
         if(!ObjectCreate(chart_id, name, OBJ_RECTANGLE_LABEL, 0, 0, 0))
            return false;
        }
      ApplyCommon(chart_id, name);
      ObjectSetInteger(chart_id, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(chart_id, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(chart_id, name, OBJPROP_XSIZE, (width < 1) ? 1 : width);
      ObjectSetInteger(chart_id, name, OBJPROP_YSIZE, (height < 1) ? 1 : height);
      ObjectSetInteger(chart_id, name, OBJPROP_BGCOLOR, background);
      ObjectSetInteger(chart_id, name, OBJPROP_COLOR, border);
      ObjectSetInteger(chart_id, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetString(chart_id, name, OBJPROP_TOOLTIP, "");
      return true;
     }

   static bool             CreateLabel(const long chart_id, const string name, const int x, const int y,
                                       const string text, const color text_color, const int font_size,
                                       const string font_name)
     {
      if(!Exists(chart_id, name))
        {
         if(!ObjectCreate(chart_id, name, OBJ_LABEL, 0, 0, 0))
            return false;
        }
      ApplyCommon(chart_id, name);
      ObjectSetInteger(chart_id, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(chart_id, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(chart_id, name, OBJPROP_COLOR, text_color);
      ObjectSetInteger(chart_id, name, OBJPROP_FONTSIZE, font_size);
      ObjectSetString(chart_id, name, OBJPROP_FONT, font_name);
      ObjectSetInteger(chart_id, name, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);
      ObjectSetString(chart_id, name, OBJPROP_TEXT, text);
      ObjectSetString(chart_id, name, OBJPROP_TOOLTIP, "");
      return true;
     }

   static bool             CreateButton(const long chart_id, const string name, const int x, const int y,
                                        const int width, const int height, const string text,
                                        const color background, const color text_color,
                                        const color border_color, const int font_size,
                                        const string font_name)
     {
      if(!Exists(chart_id, name))
        {
         if(!ObjectCreate(chart_id, name, OBJ_BUTTON, 0, 0, 0))
            return false;
        }
      ApplyCommon(chart_id, name);
      ObjectSetInteger(chart_id, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(chart_id, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(chart_id, name, OBJPROP_XSIZE, (width < 1) ? 1 : width);
      ObjectSetInteger(chart_id, name, OBJPROP_YSIZE, (height < 1) ? 1 : height);
      ObjectSetString(chart_id, name, OBJPROP_TEXT, text);
      ObjectSetInteger(chart_id, name, OBJPROP_BGCOLOR, background);
      ObjectSetInteger(chart_id, name, OBJPROP_COLOR, text_color);
      ObjectSetInteger(chart_id, name, OBJPROP_BORDER_COLOR, border_color);
      ObjectSetInteger(chart_id, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(chart_id, name, OBJPROP_FONTSIZE, font_size);
      ObjectSetString(chart_id, name, OBJPROP_FONT, font_name);
      ObjectSetInteger(chart_id, name, OBJPROP_STATE, false);
      ObjectSetString(chart_id, name, OBJPROP_TOOLTIP, text);
      return true;
     }

   static bool             CreateEdit(const long chart_id, const string name, const int x, const int y,
                                      const int width, const int height, const string text,
                                      const color background, const color text_color,
                                      const color border_color, const int font_size,
                                      const string font_name)
     {
      if(!Exists(chart_id, name))
        {
         if(!ObjectCreate(chart_id, name, OBJ_EDIT, 0, 0, 0))
            return false;
        }
      ApplyCommon(chart_id, name);
      ObjectSetInteger(chart_id, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(chart_id, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(chart_id, name, OBJPROP_XSIZE, (width < 1) ? 1 : width);
      ObjectSetInteger(chart_id, name, OBJPROP_YSIZE, (height < 1) ? 1 : height);
      ObjectSetString(chart_id, name, OBJPROP_TEXT, text);
      ObjectSetInteger(chart_id, name, OBJPROP_BGCOLOR, background);
      ObjectSetInteger(chart_id, name, OBJPROP_COLOR, text_color);
      ObjectSetInteger(chart_id, name, OBJPROP_BORDER_COLOR, border_color);
      ObjectSetInteger(chart_id, name, OBJPROP_FONTSIZE, font_size);
      ObjectSetString(chart_id, name, OBJPROP_FONT, font_name);
      ObjectSetInteger(chart_id, name, OBJPROP_ALIGN, ALIGN_LEFT);
      ObjectSetInteger(chart_id, name, OBJPROP_READONLY, false);
      ObjectSetString(chart_id, name, OBJPROP_TOOLTIP, "Risk percent per trade");
      return true;
     }

   static void             SetButtonLook(const long chart_id, const string name, const color background,
                                         const color text_color, const color border_color)
     {
      if(!Exists(chart_id, name))
         return;
      ObjectSetInteger(chart_id, name, OBJPROP_BGCOLOR, background);
      ObjectSetInteger(chart_id, name, OBJPROP_COLOR, text_color);
      ObjectSetInteger(chart_id, name, OBJPROP_BORDER_COLOR, border_color);
      ObjectSetInteger(chart_id, name, OBJPROP_STATE, false);
     }

   static void             SetLabel(const long chart_id, const string name, const string text,
                                    const color text_color)
     {
      if(!Exists(chart_id, name))
         return;
      ObjectSetString(chart_id, name, OBJPROP_TEXT, text);
      ObjectSetInteger(chart_id, name, OBJPROP_COLOR, text_color);
     }

   static void             SetLabelText(const long chart_id, const string name, const string text)
     {
      if(!Exists(chart_id, name))
         return;
      ObjectSetString(chart_id, name, OBJPROP_TEXT, text);
     }

   static void             SetButtonText(const long chart_id, const string name, const string text)
     {
      if(!Exists(chart_id, name))
         return;
      ObjectSetString(chart_id, name, OBJPROP_TEXT, text);
      ObjectSetString(chart_id, name, OBJPROP_TOOLTIP, text);
     }

   static string           GetText(const long chart_id, const string name)
     {
      if(!Exists(chart_id, name))
         return "";
      return ObjectGetString(chart_id, name, OBJPROP_TEXT);
     }

   static void             ResetButtonState(const long chart_id, const string name)
     {
      if(Exists(chart_id, name))
         ObjectSetInteger(chart_id, name, OBJPROP_STATE, false);
     }

   static void             SetBorder(const long chart_id, const string name, const color border_color)
     {
      if(!Exists(chart_id, name))
         return;
      ObjectSetInteger(chart_id, name, OBJPROP_BORDER_COLOR, border_color);
     }

   static void             DeleteAll(const long chart_id, const string prefix)
     {
      ObjectsDeleteAll(chart_id, prefix, 0, -1);
     }
  };

#endif // ASG_CONTROLS_MQH
