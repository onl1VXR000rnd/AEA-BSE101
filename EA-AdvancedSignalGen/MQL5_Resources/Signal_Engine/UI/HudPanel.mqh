//+------------------------------------------------------------------+
//| HudPanel.mqh                                                      |
//| Native-object HUD shell: layout, controls, dropdowns, log feed    |
//+------------------------------------------------------------------+
#ifndef ASG_HUD_PANEL_MQH
#define ASG_HUD_PANEL_MQH

#include "../Core/Defines.mqh"
#include "../Core/Enums.mqh"
#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"
#include "../Config/ProfilePresets.mqh"
#include "../Config/StylePresets.mqh"
#include "Theme.mqh"
#include "UiScaler.mqh"
#include "Controls.mqh"
#include "HudTabs.mqh"
#include "KeyboardHandler.mqh"

struct SHudRect
  {
   int                     x;
   int                     y;
   int                     w;
   int                     h;
  };

class IHudHost
  {
public:
   virtual void           HostToggleEngine(void) {}
   virtual void           HostCheckboxChanged(const int index, const bool enabled) {}
   virtual void           HostExportCalendar(void) {}
   virtual void           HostStateChanged(const SAsgState &state) {}
   virtual void           HostGetSnapshot(SHudSnapshot &snapshot) {}
   virtual void           HostSwitchTimeframe(const ENUM_TIMEFRAMES timeframe) {}
   virtual void           HostToggleScanner(void) {}
   virtual void           HostSwitchSymbol(const string symbol) {}
  };

class CHudPanel
  {
private:
   long                    m_chart_id;
   IHudHost               *m_host;
   CLogger                *m_logger;
   SAsgState               m_state;
   SHudSnapshot            m_snapshot;
   CUiScaler               m_scaler;
   CKeyboardHandler        m_keyboard;
   string                  m_prefix;
   bool                    m_initialized;
   bool                    m_prev_foreground;
   bool                    m_foreground_restored;
   bool                    m_restore_scale_pending;

   ENUM_ASG_DROPDOWN       m_dropdown;
   bool                    m_keep_dropdown;
   bool                    m_risk_error;
   string                  m_risk_draft;

   bool                    m_with_log;
   bool                    m_has_mismatch;
   bool                    m_zoom_adjusted;

   int                     m_margin;
   int                     m_pad;
   int                     m_gap;
   int                     m_panel_x;
   int                     m_panel_y;
   int                     m_panel_w;
   int                     m_panel_h;
   int                     m_inner_x;
   int                     m_inner_w;
   int                     m_content_y;
   int                     m_status_y;
   int                     m_log_y;

   SHudRect                m_rect_strategy;
   SHudRect                m_rect_style;
   SHudRect                m_rect_switch_tf;

   string                  Name(const string suffix) const { return m_prefix + suffix; }

   int                     ContentH(const ENUM_ASG_TAB tab, const bool mismatch)
     {
      int row_h = m_scaler.Px(ASG_HUD_ROW_HEIGHT);
      int gap = m_scaler.Px(ASG_HUD_ROW_GAP);
      int pad = m_scaler.Px(ASG_HUD_CONTENT_PAD);
      if(tab == ASG_TAB_SCANNER || tab == ASG_TAB_STATS || tab == ASG_TAB_NEWS)
         return m_scaler.Px(CHudTabs::ContentBaseHeight(tab, mismatch));
      int height = pad;
      height += (row_h + gap) * 4;
      height += m_scaler.Px(ASG_HUD_RISK_HINT_H) + gap;
      height += m_scaler.Px(ASG_HUD_CHECKBLOCK_H) + gap;
      height += m_scaler.Px(ASG_HUD_PRIMARY_BUTTON_H) + gap;
      height += gap + m_scaler.Px(ASG_HUD_MARKET_LINE_H) * 4 + gap;
      if(mismatch)
         height += row_h + gap;
      height += m_scaler.Px(ASG_HUD_STATUS_CARD_H);
      height += pad;
      return height;
     }

   int                     LogH(void)
     {
      int h = 4 + m_scaler.Px(ASG_HUD_LOG_LABEL_H) + 2 +
              ASG_HUD_LOG_LINES * m_scaler.Px(ASG_HUD_LOG_LINE_H) + 4;
      return h;
     }

   int                     MeasureHeight(const bool with_log)
     {
      int pad = m_scaler.Px(ASG_HUD_CONTENT_PAD);
      int gap = m_scaler.Px(ASG_HUD_ROW_GAP);
      int height = pad + m_scaler.Px(ASG_HUD_PROFILE_H) + gap + m_scaler.Px(ASG_HUD_HEADER_H);
      if(m_state.collapsed)
         return height + pad;
      height += gap + m_scaler.Px(ASG_HUD_TAB_H) + gap;
      height += ContentH(m_state.active_tab, m_has_mismatch);
      if(with_log)
         height += gap + LogH();
      height += pad;
      return height;
     }

   int                     AvailableHeight(void)
     {
      int margin = m_scaler.Px(ASG_HUD_MARGIN);
      int available = m_scaler.ChartHeight() - margin - m_scaler.TopOffset() - margin;
      return (available < 80) ? 80 : available;
     }

   int                     MaxChars(const int pixel_width, const int base_px_per_char)
     {
      int unit = m_scaler.Px((double)base_px_per_char);
      if(unit < 1)
         unit = 1;
      int count = pixel_width / unit;
      if(count < 4)
         count = 4;
      return count;
     }

   void                    ApplyButtonLook(const string name, const bool active, const bool disabled)
     {
      color bg = active ? CTheme::Accent() : CTheme::Control();
      color fg = active ? CTheme::OnAccent() : CTheme::TextPrimary();
      color bd = active ? CTheme::Accent() : CTheme::Border();
      if(disabled)
        {
         bg = CTheme::DisabledBg();
         fg = CTheme::DisabledText();
         bd = CTheme::Border();
        }
      CUiControls::SetButtonLook(m_chart_id, Name(name), bg, fg, bd);
     }

   void                    DrawButton(const string name, const int x, const int y, const int w,
                                      const int h, const string text, const bool active,
                                      const bool disabled, const bool mono)
     {
      color bg = active ? CTheme::Accent() : CTheme::Control();
      color fg = active ? CTheme::OnAccent() : CTheme::TextPrimary();
      color bd = active ? CTheme::Accent() : CTheme::Border();
      if(disabled)
        {
         bg = CTheme::DisabledBg();
         fg = CTheme::DisabledText();
         bd = CTheme::Border();
        }
      string font = mono ? CTheme::FontMono() : CTheme::FontUi();
      int size = m_scaler.FontPx(mono ? CTheme::FontSmall() : CTheme::FontButton());
      CUiControls::CreateButton(m_chart_id, Name(name), x, y, w, h, text, bg, fg, bd, size, font);
     }

   void                    DrawLabel(const string name, const int x, const int y, const string text,
                                     const color text_color, const int base_font, const bool mono)
     {
      string font = mono ? CTheme::FontMono() : CTheme::FontUi();
      int size = m_scaler.FontPx(base_font);
      CUiControls::CreateLabel(m_chart_id, Name(name), x, y, text, text_color, size, font);
     }

   void                    Persist(void)
     {
      if(m_host != NULL)
         m_host.HostStateChanged(m_state);
     }

   void                    LogInfo(const string message)
     {
      if(m_logger != NULL)
         m_logger.Info(message);
     }

   bool                    CheckFitZoom(const int zoom_index)
     {
      if(m_state.collapsed)
         return true;
      int saved = m_scaler.ZoomIndex();
      m_scaler.Init(m_chart_id, zoom_index);
      bool fits = (MeasureHeight(true) <= AvailableHeight());
      m_scaler.Init(m_chart_id, saved);
      return fits;
     }

   bool                    CanZoomInNow(void)
     {
      if(!m_scaler.CanZoomIn())
         return false;
      return CheckFitZoom(m_scaler.ZoomIndex() + 1);
     }

   void                    ComputeLayout(void)
     {
      m_has_mismatch = (m_snapshot.tf_mismatch && m_state.active_tab == ASG_TAB_SIGNAL);
      m_zoom_adjusted = false;

      m_scaler.Init(m_chart_id, m_state.zoom_index);
      bool fits = m_state.collapsed || (MeasureHeight(false) <= AvailableHeight());
      if(!fits)
        {
         int index = m_state.zoom_index;
         while(index > 0)
           {
            index--;
            m_scaler.Init(m_chart_id, index);
            if(MeasureHeight(false) <= AvailableHeight())
              {
               fits = true;
               break;
              }
           }
         if(index != m_state.zoom_index)
           {
            m_state.zoom_index = index;
            m_zoom_adjusted = true;
           }
         m_scaler.Init(m_chart_id, m_state.zoom_index);
        }

      m_with_log = (!m_state.collapsed && MeasureHeight(true) <= AvailableHeight());

      m_margin = m_scaler.Px(ASG_HUD_MARGIN);
      m_pad = m_scaler.Px(ASG_HUD_CONTENT_PAD);
      m_gap = m_scaler.Px(ASG_HUD_ROW_GAP);

      int chart_w = m_scaler.ChartWidth();
      m_panel_x = m_margin;
      m_panel_y = m_margin + m_scaler.TopOffset();
      m_panel_w = m_scaler.Px(ASG_HUD_BASE_WIDTH);
      int max_w = chart_w - 2 * m_margin;
      if(max_w < 120)
         max_w = 120;
      if(m_panel_w > max_w)
         m_panel_w = max_w;
      m_inner_x = m_panel_x + m_pad;
      m_inner_w = m_panel_w - 2 * m_pad;
      if(m_inner_w < 40)
         m_inner_w = 40;
      m_panel_h = MeasureHeight(m_with_log);
     }

   void                    DrawPanel(void)
     {
      CUiControls::CreateRect(m_chart_id, Name("panel"), m_panel_x, m_panel_y, m_panel_w, m_panel_h,
                              CTheme::Bg(), CTheme::Border());
     }

   void                    DrawProfileRow(const int y, const int row_h)
     {
      int gap = m_scaler.Px(2);
      int width = (m_inner_w - gap * (ASG_PROFILE_COUNT - 1)) / ASG_PROFILE_COUNT;
      for(int i = 0; i < ASG_PROFILE_COUNT; i++)
        {
         ENUM_ASG_PROFILE profile = CProfilePresets::FromIndex(i);
         bool active = (profile == m_state.profile);
         string text = CProfilePresets::Name(profile);
         DrawButton("profile_" + IntegerToString(i), m_inner_x + i * (width + gap), y, width, row_h,
                    text, active, false, false);
        }
     }

   void                    DrawHeader(const int y, const int header_h)
     {
      int text_y = y + (header_h - m_scaler.Px(11)) / 2;
      if(text_y < y)
         text_y = y;
      string title = ASG_PROGRAM_TITLE;
      DrawLabel("title", m_inner_x, text_y, title, CTheme::TextPrimary(), CTheme::FontTitle(), false);

      int bw = m_scaler.Px(26);
      int gap = m_scaler.Px(2);
      int right = m_inner_x + m_inner_w;
      int collapse_x = right - bw;
      right -= bw + gap;
      int plus_x = right - bw;
      right -= bw + gap;
      int value_w = m_scaler.Px(52);
      int value_x = right - value_w;
      right -= value_w + gap;
      int minus_x = right - bw;

      DrawButton("zoom_minus", minus_x, y, bw, header_h, "-", false, false, true);
      DrawButton("zoom_value", value_x, y, value_w, header_h, m_scaler.ZoomText(), false, false, true);
      DrawButton("zoom_plus", plus_x, y, bw, header_h, "+", false, false, true);
      DrawButton("collapse", collapse_x, y, bw, header_h, "[_]", false, false, true);

      int status_x = m_inner_x + m_scaler.Px(178);
      int status_room = minus_x - gap - status_x;
      if(status_room > m_scaler.Px(40))
        {
         int max_chars = MaxChars(status_room, 5);
         string status_text = CHudTabs::FitText(m_snapshot.state_label, max_chars);
         color status_color = CTheme::StateColor(m_snapshot.engine_state);
         DrawLabel("engine_status", status_x, text_y, status_text, status_color,
                   CTheme::FontSmall(), true);
        }
     }

   void                    DrawTabs(const int y, const int tab_h)
     {
      int gap = m_scaler.Px(2);
      int width = (m_inner_w - gap * (ASG_TAB_COUNT - 1)) / ASG_TAB_COUNT;
      for(int i = 0; i < ASG_TAB_COUNT; i++)
        {
         bool active = ((int)m_state.active_tab == i);
         DrawButton("tab_" + IntegerToString(i), m_inner_x + i * (width + gap), y, width, tab_h,
                    CHudTabs::TabName(i), active, false, false);
        }
     }

   string                  RiskHintText(void)
     {
      if(m_risk_error)
         return "Risk must be 0.05-5.00%";
      if(m_state.risk_custom)
         return "Custom risk per trade";
      return "Risk follows the selected style preset";
     }

   void                    DrawRiskHint(const int y)
     {
      color hint_color = m_risk_error ? CTheme::Risk() : CTheme::TextMuted();
      int max_chars = MaxChars(m_inner_w, 4);
      DrawLabel("risk_hint", m_inner_x, y, CHudTabs::FitText(RiskHintText(), max_chars),
                hint_color, CTheme::FontMicro(), false);
     }

   string                  StartButtonText(void)
     {
      if(m_snapshot.engine_state == ASG_ENGINE_STOPPED)
         return "START ALGO ENGINE";
      if(m_snapshot.engine_state == ASG_ENGINE_ERROR)
         return "RETRY ALGO ENGINE";
      return "STOP ALGO ENGINE";
     }

   bool                    StartButtonActive(void)
     {
      return (m_snapshot.engine_state == ASG_ENGINE_STOPPED ||
              m_snapshot.engine_state == ASG_ENGINE_ERROR);
     }

   string                  CheckboxLabel(const int index) const
     {
      switch(index)
        {
         case 0:  return "HTF";
         case 1:  return "ADX";
         case 2:  return "VOL";
         case 3:  return "SESS";
         case 4:  return "COST";
         case 5:  return "NEWS";
         case 6:  return "EMA";
         case 7:  return "BBANDS";
         case 8:  return "DONCH";
         case 9:  return "RSI";
         case 10: return "MACD";
         case 11: return "ADX";
        }
      return "";
     }

   bool                    CheckboxActive(const int index) const
     {
      if(index < 0 || index >= ASG_CHECKBOX_TOTAL_COUNT)
         return false;
      if(index < ASG_CHECKBOX_FILTER_COUNT)
         return ((m_state.filter_flags & (1 << index)) != 0);
      return ((m_state.overlay_flags & (1 << (index - ASG_CHECKBOX_FILTER_COUNT))) != 0);
     }

   void                    DrawCheckboxGrid(const int start_y)
     {
      int row_h = m_scaler.Px(ASG_HUD_ROW_HEIGHT);
      int gap = m_scaler.Px(ASG_HUD_ROW_GAP);
      int gap_x = m_scaler.Px(4);
      int cell_w = (m_inner_w - gap_x * 2) / 3;
      int label_h = m_scaler.Px(12);
      int y = start_y;
      for(int group = 0; group < 2; group++)
        {
         DrawLabel(group == 0 ? "chk_filter_head" : "chk_overlay_head", m_inner_x, y,
                   group == 0 ? "FILTERS" : "INDICATORS", CTheme::TextMuted(),
                   CTheme::FontMicro(), false);
         y += label_h;
         int base = group == 0 ? 0 : ASG_CHECKBOX_FILTER_COUNT;
         int count = group == 0 ? ASG_CHECKBOX_FILTER_COUNT : ASG_CHECKBOX_OVERLAY_COUNT;
         for(int i = 0; i < count; i++)
           {
            int index = base + i;
            int col = i % 3;
            int row = i / 3;
            string text = (CheckboxActive(index) ? "[x] " : "[ ] ") + CheckboxLabel(index);
            DrawButton("chk_" + IntegerToString(index),
                       m_inner_x + col * (cell_w + gap_x), y + row * (row_h + gap),
                       cell_w, row_h,
                       CHudTabs::FitText(text, MaxChars(cell_w - m_scaler.Px(8), 5)),
                       CheckboxActive(index), false, false);
           }
         y += 2 * (row_h + gap);
        }
     }

   void                    DrawSignalContent(const int start_y)
     {
      int y = start_y + m_pad;
      int row_h = m_scaler.Px(ASG_HUD_ROW_HEIGHT);
      int gap = m_scaler.Px(ASG_HUD_ROW_GAP);
      int label_w = m_scaler.Px(74);
      int field_x = m_inner_x + label_w;
      int field_w = m_inner_w - label_w;
      int text_offset = (row_h - m_scaler.Px(10)) / 2;
      if(text_offset < 0)
         text_offset = 0;

      // Strategy row
      DrawLabel("section_strategy", m_inner_x, y + text_offset, "STRATEGY", CTheme::TextMuted(),
                CTheme::FontSection(), false);
      SStyleRules style_rules = CStylePresets::Get(m_state.style);
      string strategy_text = CStylePresets::StrategyName(m_state.strategy);
      DrawButton("strategy", field_x, y, field_w, row_h,
                 CHudTabs::FitText(strategy_text, MaxChars(field_w - m_scaler.Px(16), 5)),
                 false, false, false);
      m_rect_strategy.x = field_x;
      m_rect_strategy.y = y;
      m_rect_strategy.w = field_w;
      m_rect_strategy.h = row_h;
      y += row_h + gap;

      // Style row
      DrawLabel("section_style", m_inner_x, y + text_offset, "STYLE", CTheme::TextMuted(),
                CTheme::FontSection(), false);
      string style_text = CStylePresets::Name(m_state.style) + "  " +
                          CHudTabs::TimeframeText(style_rules.default_tf);
      DrawButton("style", field_x, y, field_w, row_h,
                 CHudTabs::FitText(style_text, MaxChars(field_w - m_scaler.Px(16), 5)),
                 false, false, false);
      m_rect_style.x = field_x;
      m_rect_style.y = y;
      m_rect_style.w = field_w;
      m_rect_style.h = row_h;
      y += row_h + gap;

      // SMC / ICT toggle row
      DrawLabel("section_smc", m_inner_x, y + text_offset, "SMC / ICT", CTheme::TextMuted(),
                CTheme::FontSection(), false);
      DrawButton("smc", field_x, y, field_w, row_h, m_state.smc_enabled ? "ON" : "OFF",
                 m_state.smc_enabled, false, false);
      y += row_h + gap;

      // Risk row
      DrawLabel("section_risk", m_inner_x, y + text_offset, "RISK %", CTheme::TextMuted(),
                CTheme::FontSection(), false);
      int edit_w = m_scaler.Px(74);
      if(edit_w > field_w)
         edit_w = field_w;
      string risk_text = (m_risk_error && StringLen(m_risk_draft) > 0) ?
                         m_risk_draft : DoubleToString(m_state.risk_percent, 2);
      color edit_border = m_risk_error ? CTheme::Risk() : CTheme::Border();
      CUiControls::CreateEdit(m_chart_id, Name("risk_edit"), field_x, y,
                              edit_w, row_h, risk_text, CTheme::EditBg(),
                              CTheme::TextPrimary(), edit_border,
                              m_scaler.FontPx(CTheme::FontBody()), CTheme::FontMono());
      if(field_w > edit_w + m_scaler.Px(4))
         DrawLabel("risk_auto", field_x + edit_w + m_scaler.Px(6), y + text_offset,
                   m_state.risk_custom ? "(custom)" : "(auto)", CTheme::TextDim(),
                   CTheme::FontMicro(), false);
      y += row_h + gap;

      // Suggested lot row
      DrawLabel("section_lot", m_inner_x, y + text_offset, "LOT", CTheme::TextMuted(),
                CTheme::FontSection(), false);
      color lot_color = m_snapshot.lot_below_min ? CTheme::Risk() :
                        (m_snapshot.lot_valid ? CTheme::TextPrimary() : CTheme::TextDim());
      DrawLabel("lot_info", field_x, y + text_offset,
                CHudTabs::FitText(m_snapshot.lot_text, MaxChars(field_w, 5)),
                lot_color, CTheme::FontBody(), false);
      y += row_h + gap;

      // Alert channel toggles
      int half_w = (field_w - m_scaler.Px(4)) / 2;
      DrawButton("alert_push", field_x, y, half_w, row_h,
                 m_state.alert_push ? "PUSH [ON]" : "PUSH [OFF]",
                 m_state.alert_push, false, false);
      DrawButton("alert_sound", field_x + half_w + m_scaler.Px(4), y, half_w, row_h,
                 m_state.alert_sound ? "SOUND [ON]" : "SOUND [OFF]",
                 m_state.alert_sound, false, false);
      y += row_h + gap;

      DrawRiskHint(y);
      y += m_scaler.Px(ASG_HUD_RISK_HINT_H) + gap;

      // Filter and indicator toggles
      DrawCheckboxGrid(y);
      y += m_scaler.Px(ASG_HUD_CHECKBLOCK_H) + gap;

      // Primary start/stop button
      int primary_h = m_scaler.Px(ASG_HUD_PRIMARY_BUTTON_H);
      DrawButton("start", m_inner_x, y, m_inner_w, primary_h, StartButtonText(),
                 StartButtonActive(), false, false);
      y += primary_h + gap;

      // Market data block
      y += gap;
      string line_text[];
      color line_colors[];
      ArrayResize(line_text, 4);
      ArrayResize(line_colors, 4);
      GetMarketLines(line_text, line_colors);
      int line_h = m_scaler.Px(ASG_HUD_MARKET_LINE_H);
      int line_chars = MaxChars(m_inner_w, 4);
      for(int i = 0; i < 4; i++)
        {
         DrawLabel("market_" + IntegerToString(i + 1), m_inner_x, y,
                   CHudTabs::FitText(line_text[i], line_chars), line_colors[i],
                   CTheme::FontMicro(), true);
         y += line_h;
        }
      y += gap;

      // Timeframe mismatch button
      if(m_has_mismatch)
        {
         string switch_text = "SWITCH CHART TO " + m_snapshot.suggested_timeframe_text;
         DrawButton("switch_tf", m_inner_x, y, m_inner_w, row_h,
                    CHudTabs::FitText(switch_text, MaxChars(m_inner_w - m_scaler.Px(16), 5)),
                    false, false, false);
         m_rect_switch_tf.x = m_inner_x;
         m_rect_switch_tf.y = y;
         m_rect_switch_tf.w = m_inner_w;
         m_rect_switch_tf.h = row_h;
         y += row_h + gap;
        }

      // Status card
      int card_h = m_scaler.Px(ASG_HUD_STATUS_CARD_H);
      m_status_y = y;
      CUiControls::CreateRect(m_chart_id, Name("status_bg"), m_inner_x, y, m_inner_w, card_h,
                              CTheme::StatusBg(), CTheme::Border());
      color state_color = CTheme::StateColor(m_snapshot.engine_state);
      int card_chars = MaxChars(m_inner_w - m_scaler.Px(12), 5);
      DrawLabel("status_headline", m_inner_x + m_scaler.Px(6), y + m_scaler.Px(5),
                CHudTabs::FitText(m_snapshot.status_headline, card_chars), state_color,
                CTheme::FontBody(), false);
      DrawLabel("status_detail", m_inner_x + m_scaler.Px(6), y + m_scaler.Px(21),
                CHudTabs::FitText(m_snapshot.status_detail, card_chars), CTheme::TextSecondary(),
                CTheme::FontMicro(), false);
     }

   void                    DrawPlaceholderContent(const int start_y, const string title,
                                                   const string body)
     {
      int height = ContentH(m_state.active_tab, false);
      int y = start_y + m_pad;
      int box_h = height - 2 * m_pad;
      if(box_h < m_scaler.Px(30))
         box_h = m_scaler.Px(30);
      CUiControls::CreateRect(m_chart_id, Name("placeholder_bg"), m_inner_x, y, m_inner_w, box_h,
                              CTheme::Surface(), CTheme::Border());
      int chars = MaxChars(m_inner_w - m_scaler.Px(16), 5);
      DrawLabel("placeholder_title", m_inner_x + m_scaler.Px(8), y + m_scaler.Px(8),
                CHudTabs::FitText(title, chars), CTheme::TextPrimary(), CTheme::FontBody(), false);
      DrawLabel("placeholder_body", m_inner_x + m_scaler.Px(8), y + m_scaler.Px(26),
                CHudTabs::FitText(body, MaxChars(m_inner_w - m_scaler.Px(16), 4)),
                CTheme::TextMuted(), CTheme::FontMicro(), false);
     }

   void                    DrawLogBlock(const int y)
     {
      int height = LogH();
      CUiControls::CreateRect(m_chart_id, Name("log_bg"), m_inner_x, y, m_inner_w, height,
                              CTheme::Surface(), CTheme::Border());
      DrawLabel("log_title", m_inner_x + 6, y + 4, "RECENT ACTIVITY", CTheme::TextMuted(),
                CTheme::FontMicro(), false);
      int lines_y = y + 4 + m_scaler.Px(ASG_HUD_LOG_LABEL_H) + 2;
      int line_h = m_scaler.Px(ASG_HUD_LOG_LINE_H);
      int chars = MaxChars(m_inner_w - 12, 4);
      for(int i = 0; i < ASG_HUD_LOG_LINES; i++)
        {
         string text = "";
         color text_color = CTheme::TextDim();
         SLogEntry entry;
         if(m_logger != NULL && m_logger.GetRecentVisible(i, entry))
           {
            text = CHudTabs::FitText(CHudTabs::HHMM(entry.time_local) + " " + entry.message, chars);
            text_color = CTheme::LogLevelColor(entry.level);
           }
         DrawLabel("log_" + IntegerToString(i), m_inner_x + 6, lines_y + i * line_h, text,
                   text_color, CTheme::FontLog(), true);
        }
     }

   void                    DrawScannerContent(const int start_y)
     {
      int row_h = m_scaler.Px(ASG_HUD_ROW_HEIGHT);
      int gap = m_scaler.Px(ASG_HUD_ROW_GAP);
      int y = start_y + m_pad;
      int half = (m_inner_w - m_scaler.Px(4)) / 2;
      DrawButton("scanner_toggle", m_inner_x, y, half, row_h,
                 m_snapshot.scanner_enabled ? "SCANNER [ON]" : "SCANNER [OFF]",
                 m_snapshot.scanner_enabled, false, false);
      string owner_text = (m_snapshot.scanner_row_count == 0) ? "NO SYMBOLS" :
                          (m_snapshot.scanner_owner ? "OWNER: THIS CHART" : "OWNER: OTHER CHART");
      DrawLabel("scanner_owner", m_inner_x + half + m_scaler.Px(4), y + m_scaler.Px(4),
                CHudTabs::FitText(owner_text, MaxChars(half - m_scaler.Px(4), 5)),
                CTheme::TextMuted(), CTheme::FontMicro(), false);
      y += row_h + gap;
      string meta = m_snapshot.scanner_meta;
      if(StringLen(m_snapshot.scanner_exposure) > 0)
         meta = (StringLen(meta) > 0 ? meta + "  |  " : "") + "EXPOSURE " +
                m_snapshot.scanner_exposure;
      if(StringLen(meta) == 0)
         meta = "Multi-symbol watchlist (active profile only)";
      DrawLabel("scanner_meta", m_inner_x, y, CHudTabs::FitText(meta, MaxChars(m_inner_w, 5)),
                CTheme::TextSecondary(), CTheme::FontMicro(), true);
      y += row_h + gap;
      int chars = MaxChars(m_inner_w - m_scaler.Px(12), 5);
      for(int i = 0; i < ASG_SCANNER_MAX_ROWS; i++)
        {
         bool available = (i < m_snapshot.scanner_row_count);
         string line = available ? m_snapshot.scanner_lines[i] : "--";
         DrawButton("scan_row_" + IntegerToString(i), m_inner_x, y, m_inner_w, row_h,
                    CHudTabs::FitText(line, chars), false, !available, true);
         y += row_h + gap;
        }
     }

   void                    DrawNewsContent(const int start_y)
     {
      int row_h = m_scaler.Px(ASG_HUD_ROW_HEIGHT);
      int gap = m_scaler.Px(ASG_HUD_ROW_GAP);
      int line_h = m_scaler.Px(ASG_HUD_MARKET_LINE_H);
      int y = start_y + m_pad;
      int chars = MaxChars(m_inner_w, 4);
      for(int i = 0; i < 3; i++)
        {
         string text = (i < m_snapshot.macro_line_count) ? m_snapshot.macro_lines[i] : "";
         color text_color = (i == 0) ? CTheme::TextPrimary() : CTheme::TextSecondary();
         DrawLabel("macro_" + IntegerToString(i), m_inner_x, y,
                   CHudTabs::FitText(text, chars), text_color, CTheme::FontMicro(), true);
         y += line_h;
        }
      y += gap;
      DrawLabel("news_title", m_inner_x, y, "UPCOMING HIGH-IMPACT EVENTS (UTC)",
                CTheme::TextMuted(), CTheme::FontSection(), false);
      y += m_scaler.Px(16);
      for(int i = 0; i < ASG_NEWS_HUD_LINES; i++)
        {
         if(i >= m_snapshot.news_line_count)
            break;
         DrawLabel("news_" + IntegerToString(i), m_inner_x, y,
                   CHudTabs::FitText(m_snapshot.news_lines[i], chars),
                   CTheme::TextDim(), CTheme::FontMicro(), true);
         y += m_scaler.Px(15);
        }
      int height = ContentH(m_state.active_tab, false);
      int by = start_y + height - m_pad - row_h - m_scaler.Px(4);
      DrawButton("export_calendar", m_inner_x + m_scaler.Px(8), by,
                 m_inner_w - m_scaler.Px(16), row_h, "EXPORT CALENDAR CSV",
                 false, false, false);
     }

   void                    DrawPlaceholderTabs(const int start_y)
     {
      if(m_state.active_tab == ASG_TAB_SCANNER)
         DrawScannerContent(start_y);
      else if(m_state.active_tab == ASG_TAB_STATS)
         DrawPlaceholderContent(start_y, "STATS",
                                "Scorecard CSV exported to Common\\Files\\AdvancedSignalGen.");
      else
         DrawNewsContent(start_y);
     }

   void                    DrawDropdown(void)
     {
      if(m_dropdown == ASG_DROPDOWN_NONE)
         return;
      SHudRect anchor = (m_dropdown == ASG_DROPDOWN_STRATEGY) ? m_rect_strategy : m_rect_style;
      int count = (m_dropdown == ASG_DROPDOWN_STRATEGY) ? ASG_STRATEGY_COUNT : ASG_STYLE_COUNT;
      int item_h = m_scaler.Px(ASG_HUD_DROPDOWN_ITEM_H);
      int pad = m_scaler.Px(4);
      int bg_h = count * item_h + pad * 2;
      int x = anchor.x;
      int w = anchor.w;
      int y = anchor.y + anchor.h + m_scaler.Px(2);
      int chart_h = m_scaler.ChartHeight();
      if(y + bg_h > chart_h - 2)
         y = anchor.y - bg_h - m_scaler.Px(2);
      if(y < 2)
         y = 2;
      CUiControls::CreateRect(m_chart_id, Name("dd_bg"), x, y, w, bg_h,
                              CTheme::Control(), CTheme::BorderStrong());
      for(int i = 0; i < count; i++)
        {
         bool selected = false;
         string text = "";
         if(m_dropdown == ASG_DROPDOWN_STRATEGY)
           {
            ENUM_ASG_STRATEGY strategy = CStylePresets::StrategyFromIndex(i);
            selected = (strategy == m_state.strategy);
            text = CStylePresets::StrategyName(strategy);
           }
         else
           {
            ENUM_ASG_STYLE style = CStylePresets::FromIndex(i);
            selected = (style == m_state.style);
            SStyleRules rules = CStylePresets::Get(style);
            text = CStylePresets::Name(style) + "  " + CHudTabs::TimeframeText(rules.default_tf);
           }
         DrawButton("dd_item_" + IntegerToString(i), x + m_scaler.Px(2),
                    y + pad + i * item_h, w - m_scaler.Px(4), item_h,
                    CHudTabs::FitText(text, MaxChars(w - m_scaler.Px(12), 5)),
                    selected, false, false);
        }
     }

   void                    Rebuild(void)
     {
      if(!m_initialized)
         return;
      if(m_host != NULL)
         m_host.HostGetSnapshot(m_snapshot);

      ComputeLayout();

      CUiControls::DeleteAll(m_chart_id, m_prefix);
      DrawPanel();

      int y = m_panel_y + m_pad;
      int profile_h = m_scaler.Px(ASG_HUD_PROFILE_H);
      int header_h = m_scaler.Px(ASG_HUD_HEADER_H);
      int tab_h = m_scaler.Px(ASG_HUD_TAB_H);

      DrawProfileRow(y, profile_h);
      y += profile_h + m_gap;
      DrawHeader(y, header_h);
      y += header_h + m_gap;

      if(!m_state.collapsed)
        {
         DrawTabs(y, tab_h);
         y += tab_h + m_gap;
         m_content_y = y;
         if(m_state.active_tab == ASG_TAB_SIGNAL)
            DrawSignalContent(y);
         else
            DrawPlaceholderTabs(y);
         y += ContentH(m_state.active_tab, m_has_mismatch);
         if(m_with_log)
           {
            y += m_gap;
            m_log_y = y;
            DrawLogBlock(y);
            y += LogH();
           }
        }
      else
        {
         m_content_y = y;
         m_status_y = y;
         m_log_y = y;
        }

      DrawDropdown();
      ChartRedraw(m_chart_id);

      if(m_dropdown != ASG_DROPDOWN_NONE)
         m_keep_dropdown = false;

      if(m_zoom_adjusted)
        {
         LogInfo("HUD zoom reduced to " + m_scaler.ZoomText() + " to fit the chart window");
         Persist();
        }
     }

public:
                        CHudPanel(void)
     {
      m_chart_id = 0;
      m_host = NULL;
      m_logger = NULL;
      m_prefix = "";
      m_initialized = false;
      m_prev_foreground = true;
      m_foreground_restored = false;
      m_restore_scale_pending = false;
      m_dropdown = ASG_DROPDOWN_NONE;
      m_keep_dropdown = false;
      m_risk_error = false;
      m_risk_draft = "";
      m_with_log = true;
      m_has_mismatch = false;
      m_zoom_adjusted = false;
      m_margin = 8;
      m_pad = 8;
      m_gap = 4;
      m_panel_x = 0;
      m_panel_y = 0;
      m_panel_w = 0;
      m_panel_h = 0;
      m_inner_x = 0;
      m_inner_w = 0;
      m_content_y = 0;
      m_status_y = 0;
      m_log_y = 0;
      m_rect_strategy.x = 0;
      m_rect_strategy.y = 0;
      m_rect_strategy.w = 0;
      m_rect_strategy.h = 0;
      m_rect_style = m_rect_strategy;
      m_rect_switch_tf = m_rect_strategy;
     }

   bool                    Init(const long chart_id, IHudHost *host, const SAsgState &state,
                               CLogger *logger)
     {
      m_chart_id = chart_id;
      m_host = host;
      m_logger = logger;
      m_state = state;
      m_prefix = ASG_OBJECT_PREFIX_BASE + IntegerToString((long)chart_id) + "_";
      m_scaler.Init(chart_id, m_state.zoom_index);
      m_keyboard.Init(chart_id);

      long foreground = 0;
      if(ChartGetInteger(chart_id, CHART_FOREGROUND, 0, foreground))
        {
         m_prev_foreground = (foreground != 0);
         ChartSetInteger(chart_id, CHART_FOREGROUND, 0, false);
         m_foreground_restored = true;
        }

      m_initialized = true;
      if(m_host != NULL)
         m_host.HostGetSnapshot(m_snapshot);
      Rebuild();
      if(!CUiControls::Exists(m_chart_id, Name("panel")))
        {
         m_logger.Error(StringFormat("HUD panel object could not be created on chart %I64d, error %d",
                                     chart_id, GetLastError()));
         return false;
        }
      return true;
     }

   void                    Deinit(void)
     {
      if(!m_initialized)
         return;
      CUiControls::DeleteAll(m_chart_id, m_prefix);
      if(m_foreground_restored)
         ChartSetInteger(m_chart_id, CHART_FOREGROUND, 0, m_prev_foreground);
      ChartRedraw(m_chart_id);
      m_initialized = false;
     }

   bool                    IsInitialized(void) const { return m_initialized; }

   void                    SyncState(const SAsgState &state)
     {
      m_state = state;
     }

   void                    RequestLayout(void)
     {
      if(!m_initialized)
         return;
      m_dropdown = ASG_DROPDOWN_NONE;
      Rebuild();
     }

   void                    OnChartResize(void)
     {
      if(m_restore_scale_pending)
        {
         m_keyboard.RestoreChartScale();
         if(m_keyboard.ScaleIsRestored())
            m_restore_scale_pending = false;
        }
      RequestLayout();
     }

   void                    OnChartClick(void)
     {
      if(!m_initialized)
         return;
      if(m_dropdown != ASG_DROPDOWN_NONE)
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         Rebuild();
        }
     }

   void                    OnKeyDown(const long key_code)
     {
      if(!m_initialized)
         return;
      ENUM_ASG_HOTKEY action = m_keyboard.ActionFor(key_code);
      if(action == ASG_HOTKEY_CLOSE_OVERLAY)
        {
         if(m_dropdown != ASG_DROPDOWN_NONE)
           {
            m_dropdown = ASG_DROPDOWN_NONE;
            Rebuild();
           }
         return;
        }
      if(action == ASG_HOTKEY_ZOOM_IN || action == ASG_HOTKEY_ZOOM_OUT)
        {
         m_keyboard.RestoreChartScale();
         int index = m_state.zoom_index;
         if(action == ASG_HOTKEY_ZOOM_IN)
           {
            if(CanZoomInNow())
               index = index + 1;
           }
         else
           {
            if(m_scaler.CanZoomOut())
               index = index - 1;
           }
         if(index != m_state.zoom_index)
           {
            m_state.zoom_index = CUiScaler::ClampIndex(index);
            m_dropdown = ASG_DROPDOWN_NONE;
            m_restore_scale_pending = true;
            Persist();
            Rebuild();
           }
         m_keyboard.RestoreChartScale();
         return;
        }
      m_keyboard.CaptureChartScale();
     }

   void                    OnEditEnd(const string name)
     {
      if(!m_initialized)
         return;
      if(StringFind(name, m_prefix) != 0)
         return;
      string suffix = StringSubstr(name, StringLen(m_prefix));
      if(suffix != "risk_edit")
         return;

      string raw = CUiControls::GetText(m_chart_id, Name("risk_edit"));
      StringTrimLeft(raw);
      StringTrimRight(raw);
      string normalized = raw;
      StringReplace(normalized, ",", ".");

      bool valid = (StringLen(normalized) > 0 && StringLen(normalized) <= 6);
      int dot_count = 0;
      if(valid)
        {
         for(int i = 0; i < StringLen(normalized); i++)
           {
            ushort ch = StringGetCharacter(normalized, i);
            if(ch == '.')
              {
               dot_count++;
               if(dot_count > 1)
                  valid = false;
              }
            else if(ch < '0' || ch > '9')
               valid = false;
           }
        }
      double value = 0.0;
      if(valid)
        {
         value = StringToDouble(normalized);
         if(value < ASG_RISK_MIN_PERCENT || value > ASG_RISK_MAX_PERCENT)
            valid = false;
        }

      if(!valid)
        {
         m_risk_error = true;
         m_risk_draft = raw;
         CUiControls::SetBorder(m_chart_id, Name("risk_edit"), CTheme::Risk());
         int max_chars = MaxChars(m_inner_w, 4);
         CUiControls::SetLabel(m_chart_id, Name("risk_hint"),
                               CHudTabs::FitText("Risk must be 0.05-5.00%", max_chars),
                               CTheme::Risk());
         ChartRedraw(m_chart_id);
         if(m_logger != NULL)
            m_logger.Warn("Invalid risk percent input: " + raw);
         return;
        }

      m_risk_error = false;
      m_risk_draft = "";
      m_state.risk_percent = NormalizeDouble(value, 2);
      m_state.risk_custom = true;
      Persist();
      if(m_logger != NULL)
         m_logger.Info("Risk percent set to " + DoubleToString(m_state.risk_percent, 2) + "%");
      Rebuild();
     }

   void                    OnObjectClick(const string name)
     {
      if(!m_initialized)
         return;
      if(StringFind(name, m_prefix) != 0)
        {
         if(m_dropdown != ASG_DROPDOWN_NONE)
           {
            m_dropdown = ASG_DROPDOWN_NONE;
            Rebuild();
           }
         return;
        }
      string suffix = StringSubstr(name, StringLen(m_prefix));
      CUiControls::ResetButtonState(m_chart_id, name);
      if(m_risk_error)
        {
         m_risk_error = false;
         m_risk_draft = "";
        }

      int index = -1;
      if(ParseIndexed(suffix, "dd_item_", index))
        {
         ApplyDropdownSelection(index);
         return;
        }
      if(ParseIndexed(suffix, "profile_", index))
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         ApplyProfile(index);
         return;
        }
      if(ParseIndexed(suffix, "tab_", index))
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         ApplyTab(index);
         return;
        }
      if(ParseIndexed(suffix, "chk_", index))
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         if(index < 0 || index >= ASG_CHECKBOX_TOTAL_COUNT)
            return;
         bool next = !CheckboxActive(index);
         if(index < ASG_CHECKBOX_FILTER_COUNT)
           {
            int bit = (1 << index);
            if(next)
               m_state.filter_flags |= bit;
            else
               m_state.filter_flags &= (~bit);
           }
         else
           {
            int bit = (1 << (index - ASG_CHECKBOX_FILTER_COUNT));
            if(next)
               m_state.overlay_flags |= bit;
            else
               m_state.overlay_flags &= (~bit);
           }
         if(m_host != NULL)
            m_host.HostCheckboxChanged(index, next);
         Rebuild();
         return;
        }
      if(suffix == "export_calendar")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         if(m_host != NULL)
            m_host.HostExportCalendar();
         Rebuild();
         return;
        }
      if(suffix == "scanner_toggle")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         if(m_host != NULL)
            m_host.HostToggleScanner();
         Rebuild();
         return;
        }
      if(ParseIndexed(suffix, "scan_row_", index))
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         if(m_host != NULL && index >= 0 && index < m_snapshot.scanner_row_count &&
            StringLen(m_snapshot.scanner_symbols[index]) > 0)
            m_host.HostSwitchSymbol(m_snapshot.scanner_symbols[index]);
         Rebuild();
         return;
        }
      if(suffix == "strategy")
        {
         ToggleDropdown(ASG_DROPDOWN_STRATEGY);
         return;
        }
      if(suffix == "style")
        {
         ToggleDropdown(ASG_DROPDOWN_STYLE);
         return;
        }
      if(suffix == "smc")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         m_state.smc_enabled = !m_state.smc_enabled;
         Persist();
         LogInfo("SMC/ICT overlay " + (m_state.smc_enabled ? "ON" : "OFF"));
         Rebuild();
         return;
        }
      if(suffix == "alert_push")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         m_state.alert_push = !m_state.alert_push;
         Persist();
         LogInfo("Push alerts " + (m_state.alert_push ? "ON" : "OFF"));
         Rebuild();
         return;
        }
      if(suffix == "alert_sound")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         m_state.alert_sound = !m_state.alert_sound;
         Persist();
         LogInfo("Sound alerts " + (m_state.alert_sound ? "ON" : "OFF"));
         Rebuild();
         return;
        }
      if(suffix == "start")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         if(m_host != NULL)
            m_host.HostToggleEngine();
         Rebuild();
         return;
        }
      if(suffix == "switch_tf")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         if(m_host != NULL)
            m_host.HostSwitchTimeframe(m_snapshot.suggested_timeframe);
         return;
        }
      if(suffix == "collapse")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         m_state.collapsed = !m_state.collapsed;
         Persist();
         Rebuild();
         return;
        }
      if(suffix == "zoom_minus")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         if(m_scaler.CanZoomOut())
            ApplyZoom(m_state.zoom_index - 1);
         else
            Rebuild();
         return;
        }
      if(suffix == "zoom_plus")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         if(CanZoomInNow())
            ApplyZoom(m_state.zoom_index + 1);
         else
            Rebuild();
         return;
        }
      if(suffix == "zoom_value")
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         ApplyZoomReset();
         return;
        }
      if(m_dropdown != ASG_DROPDOWN_NONE)
        {
         m_dropdown = ASG_DROPDOWN_NONE;
         Rebuild();
        }
     }

   void                    UpdateDynamic(void)
     {
      if(!m_initialized)
         return;
      if(m_host != NULL)
         m_host.HostGetSnapshot(m_snapshot);

      if(m_restore_scale_pending)
        {
         m_keyboard.RestoreChartScale();
         if(m_keyboard.ScaleIsRestored())
            m_restore_scale_pending = false;
        }

      color state_color = CTheme::StateColor(m_snapshot.engine_state);
      if(CUiControls::Exists(m_chart_id, Name("engine_status")))
        {
         int bw = m_scaler.Px(26);
         int value_w = m_scaler.Px(52);
         int gap = m_scaler.Px(2);
         int status_x = m_inner_x + m_scaler.Px(178);
         int room = (m_inner_x + m_inner_w - bw * 3 - value_w - gap * 3) - gap - status_x;
         if(room > m_scaler.Px(40))
            CUiControls::SetLabel(m_chart_id, Name("engine_status"),
                                  CHudTabs::FitText(m_snapshot.state_label, MaxChars(room, 5)),
                                  state_color);
        }

      if(CUiControls::Exists(m_chart_id, Name("zoom_value")))
        {
         string zoom_text = CanZoomInNow() ? m_scaler.ZoomText() : "MAX SIZE";
         CUiControls::SetButtonText(m_chart_id, Name("zoom_value"), zoom_text);
         ApplyButtonLook("zoom_plus", false, !CanZoomInNow());
         ApplyButtonLook("zoom_minus", false, !m_scaler.CanZoomOut());
         ApplyButtonLook("zoom_value", false, false);
        }

      if(CUiControls::Exists(m_chart_id, Name("start")))
        {
         CUiControls::SetButtonText(m_chart_id, Name("start"), StartButtonText());
         ApplyButtonLook("start", StartButtonActive(), false);
        }

      if(CUiControls::Exists(m_chart_id, Name("switch_tf")))
        {
         int row_h = m_scaler.Px(ASG_HUD_ROW_HEIGHT);
         string switch_text = "SWITCH CHART TO " + m_snapshot.suggested_timeframe_text;
         CUiControls::SetButtonText(m_chart_id, Name("switch_tf"),
                                    CHudTabs::FitText(switch_text,
                                                      MaxChars(m_inner_w - m_scaler.Px(16), 5)));
         CUiControls::ResetButtonState(m_chart_id, Name("switch_tf"));
        }

      if(CUiControls::Exists(m_chart_id, Name("status_headline")))
        {
         int card_chars = MaxChars(m_inner_w - m_scaler.Px(12), 5);
         CUiControls::SetLabel(m_chart_id, Name("status_headline"),
                               CHudTabs::FitText(m_snapshot.status_headline, card_chars),
                               state_color);
         CUiControls::SetLabel(m_chart_id, Name("status_detail"),
                               CHudTabs::FitText(m_snapshot.status_detail, card_chars),
                               CTheme::TextSecondary());
        }

      string line_text[];
      color line_colors[];
      ArrayResize(line_text, 4);
      ArrayResize(line_colors, 4);
      GetMarketLines(line_text, line_colors);
      int line_chars = MaxChars(m_inner_w, 4);
      for(int i = 0; i < 4; i++)
        {
         string marker = "market_" + IntegerToString(i + 1);
         if(CUiControls::Exists(m_chart_id, Name(marker)))
            CUiControls::SetLabel(m_chart_id, Name(marker),
                                  CHudTabs::FitText(line_text[i], line_chars), line_colors[i]);
        }

      if(CUiControls::Exists(m_chart_id, Name("risk_hint")) && !m_risk_error)
         CUiControls::SetLabel(m_chart_id, Name("risk_hint"),
                               CHudTabs::FitText(RiskHintText(), MaxChars(m_inner_w, 4)),
                               CTheme::TextMuted());

      if(CUiControls::Exists(m_chart_id, Name("log_bg")))
        UpdateLogLines();

      ChartRedraw(m_chart_id);
     }

   void                    GetMarketLines(string &lines[], color &colors[])
     {
      lines[0] = "";
      lines[1] = "";
      lines[2] = "";
      lines[3] = "";
      colors[0] = CTheme::TextSecondary();
      colors[1] = CTheme::TextSecondary();
      colors[2] = CTheme::TextSecondary();
      colors[3] = CTheme::TextSecondary();

      if(!m_snapshot.market_valid && StringLen(m_snapshot.market_error) > 0)
        {
         lines[0] = "MARKET DATA ERROR: " + m_snapshot.market_error;
         colors[0] = CTheme::Risk();
        }
      else
        {
         lines[0] = StringFormat("%s %s  %s  SPREAD %d pts", m_snapshot.symbol,
                                 m_snapshot.timeframe_text, m_snapshot.class_text,
                                 m_snapshot.spread_points);
         colors[0] = CTheme::TextPrimary();
        }

      lines[1] = "SESSION " + m_snapshot.session_text + "  " +
                 (m_snapshot.market_open ? "MARKET OPEN" : "MARKET CLOSED") +
                 "  ROLLOVER " + m_snapshot.rollover_text;
      colors[1] = m_snapshot.market_open ? CTheme::Bull() : CTheme::Risk();

      lines[2] = "SERVER " + m_snapshot.server_time_text +
                 "  UTC " + m_snapshot.utc_time_text +
                 "  LOCAL " + m_snapshot.local_time_text +
                 "  " + m_snapshot.server_offset_text +
                 " " + m_snapshot.time_rule_text;
      colors[2] = (StringLen(m_snapshot.time_warning) > 0) ? CTheme::Warning() : CTheme::TextSecondary();

      string atr_text = m_snapshot.atr_valid ? DoubleToString(m_snapshot.atr, 2) : "--";
      string adx_text = m_snapshot.adx_valid ? DoubleToString(m_snapshot.adx, 1) : "--";
      lines[3] = "ATR " + atr_text + "  ADX " + adx_text + "  |  " + m_snapshot.cost_text;
      colors[3] = !m_snapshot.cost_valid ? CTheme::Warning() :
                  (m_snapshot.cost_gate_passed ? CTheme::Bull() : CTheme::Warning());
     }

   void                    UpdateLogLines(void)
     {
      int chars = MaxChars(m_inner_w - 12, 4);
      for(int i = 0; i < ASG_HUD_LOG_LINES; i++)
        {
         string marker = "log_" + IntegerToString(i);
         if(!CUiControls::Exists(m_chart_id, Name(marker)))
            continue;
         string text = "";
         color text_color = CTheme::TextDim();
         SLogEntry entry;
         if(m_logger != NULL && m_logger.GetRecentVisible(i, entry))
           {
            text = CHudTabs::FitText(CHudTabs::HHMM(entry.time_local) + " " + entry.message, chars);
            text_color = CTheme::LogLevelColor(entry.level);
           }
         CUiControls::SetLabel(m_chart_id, Name(marker), text, text_color);
        }
     }

   void                    ApplyZoom(const int index)
     {
      int clamped = CUiScaler::ClampIndex(index);
      if(clamped == m_state.zoom_index)
         return;
      m_state.zoom_index = clamped;
      Persist();
      LogInfo("HUD zoom set to " + IntegerToString(CUiScaler::ZoomPercentForIndex(clamped)) + "%");
      Rebuild();
     }

   void                    ApplyZoomReset(void)
     {
      int reset_index = CUiScaler::NearestIndexForPercent(100);
      while(reset_index > 0 && !CheckFitZoom(reset_index))
         reset_index--;
      int clamped = CUiScaler::ClampIndex(reset_index);
      if(clamped == m_state.zoom_index)
        {
         Rebuild();
         return;
        }
      ApplyZoom(clamped);
     }

   void                    ApplyDropdownSelection(const int item_index)
     {
      if(m_dropdown == ASG_DROPDOWN_STRATEGY)
        {
         ENUM_ASG_STRATEGY strategy = CStylePresets::StrategyFromIndex(item_index);
         m_state.strategy = strategy;
         m_dropdown = ASG_DROPDOWN_NONE;
         Persist();
         LogInfo("Strategy switched to " + CStylePresets::StrategyName(strategy));
         Rebuild();
         return;
        }
      if(m_dropdown == ASG_DROPDOWN_STYLE)
        {
         ENUM_ASG_STYLE style = CStylePresets::FromIndex(item_index);
         m_state.style = style;
         if(!m_state.risk_custom)
            m_state.risk_percent = CStylePresets::Get(style).default_risk_percent;
         m_dropdown = ASG_DROPDOWN_NONE;
         Persist();
         LogInfo("Style switched to " + CStylePresets::Name(style));
         Rebuild();
         return;
        }
      m_dropdown = ASG_DROPDOWN_NONE;
      Rebuild();
     }

   void                    ApplyProfile(const int item_index)
     {
      ENUM_ASG_PROFILE profile = CProfilePresets::FromIndex(item_index);
      if(profile == m_state.profile)
        {
         Rebuild();
         return;
        }
      m_state.profile = profile;
      Persist();
      LogInfo("Profile switched to " + CProfilePresets::Name(profile));
      Rebuild();
     }

   void                    ApplyTab(const int item_index)
     {
      if(item_index < 0 || item_index >= ASG_TAB_COUNT)
         return;
      m_risk_error = false;
      m_risk_draft = "";
      m_state.active_tab = (ENUM_ASG_TAB)item_index;
      Persist();
      Rebuild();
     }

   void                    ToggleDropdown(const ENUM_ASG_DROPDOWN which)
     {
      if(m_dropdown == which)
         m_dropdown = ASG_DROPDOWN_NONE;
      else
         m_dropdown = which;
      m_keep_dropdown = true;
      Rebuild();
     }

   bool                    ParseIndexed(const string suffix, const string base_name, int &index)
     {
      int base_len = StringLen(base_name);
      if(StringLen(suffix) <= base_len)
         return false;
      if(StringSubstr(suffix, 0, base_len) != base_name)
         return false;
      string tail = StringSubstr(suffix, base_len);
      for(int i = 0; i < StringLen(tail); i++)
        {
         ushort ch = StringGetCharacter(tail, i);
         if(ch < '0' || ch > '9')
            return false;
        }
      index = (int)StringToInteger(tail);
      return true;
     }
  };

#endif // ASG_HUD_PANEL_MQH
