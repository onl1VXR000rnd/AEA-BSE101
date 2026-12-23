//+------------------------------------------------------------------+
//| CostModel.mqh                                                     |
//| Spread, commission detection and transaction cost in R            |
//+------------------------------------------------------------------+
#ifndef ASG_COST_MODEL_MQH
#define ASG_COST_MODEL_MQH

#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"
#include "../Config/ProfilePresets.mqh"

#define ASG_COST_SLOT_COUNT 512

class CCostModel
  {
private:
   CLogger                 *m_logger;
   string                  m_symbol;
   double                  m_tick_size;
   double                  m_tick_value;
   double                  m_point;
   double                  m_spread_price;
   int                     m_spread_points;
   double                  m_commission_per_lot;
   bool                    m_commission_known;
   bool                    m_commission_auto;
   int                     m_slippage_points;
   string                  m_warning;
   bool                    m_initialized;

   static void             InsertSort(double &data[], const int count)
     {
      for(int index = 1; index < count; index++)
        {
         double value = data[index];
         int cursor = index - 1;
         while(cursor >= 0 && data[cursor] > value)
           {
            data[cursor + 1] = data[cursor];
            cursor--;
           }
         data[cursor + 1] = value;
        }
     }

   void                    DetectCommission(const string symbol)
     {
      m_commission_known = false;
      m_commission_per_lot = 0.0;
      m_warning = "";

      datetime from_time = TimeCurrent() - (datetime)(ASG_COMMISSION_LOOKBACK_DAYS * ASG_SECONDS_DAY);
      if(!HistorySelect(from_time, TimeCurrent() + 60))
        {
         m_warning = "Deal history unavailable; commission set to 0";
         if(m_logger != NULL)
            m_logger->Warn(m_warning);
         return;
        }

      ulong slot_id[ASG_COST_SLOT_COUNT];
      double slot_commission[ASG_COST_SLOT_COUNT];
      double slot_in_volume[ASG_COST_SLOT_COUNT];
      double slot_out_volume[ASG_COST_SLOT_COUNT];
      bool slot_used[ASG_COST_SLOT_COUNT];
      bool slot_final[ASG_COST_SLOT_COUNT];
      ArrayInitialize(slot_id, 0);
      ArrayInitialize(slot_commission, 0.0);
      ArrayInitialize(slot_in_volume, 0.0);
      ArrayInitialize(slot_out_volume, 0.0);
      for(int slot = 0; slot < ASG_COST_SLOT_COUNT; slot++)
        {
         slot_used[slot]  = false;
         slot_final[slot] = false;
        }

      double samples[ASG_COMMISSION_MAX_SAMPLES];
      int sample_count = 0;
      int total = HistoryDealsTotal();

      for(int index = total - 1; index >= 0 && sample_count < ASG_COMMISSION_MAX_SAMPLES; index--)
        {
         ulong ticket = HistoryDealGetTicket(index);
         if(ticket == 0)
            continue;
         string deal_symbol = HistoryDealGetString(ticket, DEAL_SYMBOL);
         if(deal_symbol != symbol)
            continue;
         long deal_type = HistoryDealGetInteger(ticket, DEAL_TYPE);
         if(deal_type != DEAL_TYPE_BUY && deal_type != DEAL_TYPE_SELL)
            continue;
         ulong position_id = (ulong)HistoryDealGetInteger(ticket, DEAL_POSITION_ID);
         if(position_id == 0)
            continue;

         int hash = (int)(position_id % ASG_COST_SLOT_COUNT);
         int slot = -1;
         for(int probe = 0; probe < ASG_COST_SLOT_COUNT; probe++)
           {
            int candidate = (hash + probe) % ASG_COST_SLOT_COUNT;
            if(slot_used[candidate] && slot_id[candidate] == position_id)
              {
               slot = candidate;
               break;
              }
           }
         if(slot < 0)
           {
            for(int probe = 0; probe < ASG_COST_SLOT_COUNT; probe++)
              {
               int candidate = (hash + probe) % ASG_COST_SLOT_COUNT;
               if(!slot_used[candidate])
                 {
                  slot = candidate;
                  slot_used[slot] = true;
                  slot_id[slot] = position_id;
                  break;
                 }
              }
           }
         if(slot < 0)
            continue;
         if(slot_final[slot])
            continue;

         double volume = HistoryDealGetDouble(ticket, DEAL_VOLUME);
         double commission = HistoryDealGetDouble(ticket, DEAL_COMMISSION) +
                             HistoryDealGetDouble(ticket, DEAL_FEE);
         slot_commission[slot] += commission;

         long entry = HistoryDealGetInteger(ticket, DEAL_ENTRY);
         if(entry == DEAL_ENTRY_IN)
            slot_in_volume[slot] += volume;
         else
            slot_out_volume[slot] += volume;

         if(slot_in_volume[slot] > 0.0 && slot_out_volume[slot] >= slot_in_volume[slot] * 0.999)
           {
            double per_lot = MathAbs(slot_commission[slot]) / slot_out_volume[slot];
            samples[sample_count] = per_lot;
            sample_count++;
            slot_final[slot] = true;
           }
        }

      if(sample_count <= 0)
        {
         m_warning = "Commission not detected; set InpCommissionPerLot manually";
         if(m_logger != NULL)
            m_logger->Warn(m_warning);
         return;
        }

      InsertSort(samples, sample_count);
      if(sample_count % 2 == 1)
         m_commission_per_lot = samples[sample_count / 2];
      else
         m_commission_per_lot = (samples[sample_count / 2 - 1] + samples[sample_count / 2]) * 0.5;
      m_commission_known = true;
      if(m_logger != NULL)
         m_logger->Info(StringFormat("Commission detected: %.2f per lot (%d closed positions)",
                                     m_commission_per_lot, sample_count));
     }

public:
                        CCostModel(void)
     {
      m_logger             = NULL;
      m_symbol             = "";
      m_tick_size          = 0.0;
      m_tick_value         = 0.0;
      m_point              = 0.0;
      m_spread_price       = 0.0;
      m_spread_points      = 0;
      m_commission_per_lot = 0.0;
      m_commission_known   = false;
      m_commission_auto    = false;
      m_slippage_points    = 0;
      m_warning            = "";
      m_initialized        = false;
     }

   bool                    Init(const SResolvedSymbol &resolved, const double manual_commission,
                               const int slippage_points, CLogger *logger)
     {
      m_logger = logger;
      m_symbol = resolved.broker_symbol;
      m_tick_size = resolved.tick_size;
      m_tick_value = resolved.tick_value;
      m_point = resolved.point;
      m_slippage_points = (slippage_points > 0) ? slippage_points : 0;
      m_spread_price = 0.0;
      m_spread_points = 0;
      m_commission_per_lot = 0.0;
      m_commission_known = false;
      m_commission_auto = (manual_commission < 0.0);
      m_warning = "";
      m_initialized = resolved.valid && m_tick_size > 0.0 && m_tick_value > 0.0;

      if(manual_commission < 0.0)
         DetectCommission(m_symbol);
      else
        {
         m_commission_per_lot = manual_commission;
         m_commission_known = true;
         if(m_logger != NULL)
            m_logger->Info(StringFormat("Commission manual: %.2f per lot", m_commission_per_lot));
        }

      if(m_tick_value <= 0.0)
         m_warning = "Tick value unavailable; cost model disabled";
      if(!m_initialized && m_logger != NULL)
         m_logger->Warn("Cost model is not available for " + m_symbol);
      return m_initialized;
     }

   void                    Refresh(const SSymbolContext &context)
     {
      if(!context.valid)
         return;
      m_spread_price = context.spread_price;
      m_spread_points = context.spread_points;
     }

   double                  MaxCostR(const ENUM_ASG_PROFILE profile, const ENUM_ASG_STYLE style) const
     {
      SProfileRules rules = CProfilePresets::Get(profile);
      int style_index = (int)style;
      if(style_index < 0 || style_index >= ASG_STYLE_COUNT)
         style_index = ASG_STYLE_DAY;
      return rules.max_cost_r[style_index];
     }

   bool                    Estimate(const double sl_distance_price, const ENUM_ASG_PROFILE profile,
                                    const ENUM_ASG_STYLE style, SCostEstimate &estimate) const
     {
      estimate.valid               = false;
      estimate.commission_known    = m_commission_known;
      estimate.spread_price        = m_spread_price;
      estimate.commission_per_lot  = m_commission_per_lot;
      estimate.spread_cost_r       = 0.0;
      estimate.commission_cost_r   = 0.0;
      estimate.slippage_cost_r     = 0.0;
      estimate.total_cost_r        = 0.0;
      estimate.max_cost_r          = MaxCostR(profile, style);
      estimate.passes              = false;
      estimate.reason              = "";

      if(!m_initialized)
        {
         estimate.reason = "Cost model unavailable";
         return false;
        }
      if(sl_distance_price <= 0.0)
        {
         estimate.reason = "SL distance must be positive";
         return false;
        }

      double loss_per_lot = (sl_distance_price / m_tick_size) * m_tick_value;
      if(loss_per_lot <= 0.0)
        {
         estimate.reason = "Loss per lot is zero";
         return false;
        }
      double spread_money = (m_spread_price / m_tick_size) * m_tick_value;
      double slippage_price = (double)m_slippage_points * m_point;
      double slippage_money = (slippage_price / m_tick_size) * m_tick_value;

      estimate.spread_cost_r = spread_money / loss_per_lot;
      estimate.commission_cost_r = m_commission_per_lot / loss_per_lot;
      estimate.slippage_cost_r = slippage_money / loss_per_lot;
      estimate.total_cost_r = estimate.spread_cost_r + estimate.commission_cost_r + estimate.slippage_cost_r;
      estimate.valid = true;

      if(!m_commission_known)
        {
         estimate.passes = false;
         estimate.reason = "Commission unknown";
         return true;
        }
      estimate.passes = (estimate.total_cost_r <= estimate.max_cost_r + 0.0000001);
      if(estimate.passes)
         estimate.reason = "OK";
      else
         estimate.reason = StringFormat("COST %.2fR > %.2fR", estimate.total_cost_r, estimate.max_cost_r);
      return true;
     }

   bool                    IsInitialized(void) const       { return m_initialized; }
   bool                    IsCommissionKnown(void) const   { return m_commission_known; }
   double                  CommissionPerLot(void) const    { return m_commission_per_lot; }
   int                     SpreadPoints(void) const        { return m_spread_points; }
   int                     SlippagePoints(void) const      { return m_slippage_points; }
   string                  Warning(void) const             { return m_warning; }
   string                  Symbol(void) const              { return m_symbol; }
  };

#endif // ASG_COST_MODEL_MQH
