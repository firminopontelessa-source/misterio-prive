import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.120.0';

const config = window.MP_SUPABASE_CONFIG;
export const supabaseReady = Boolean(config?.url && config?.publishableKey);
export const supabase = supabaseReady
  ? createClient(config.url, config.publishableKey, {
      auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true }
    })
  : null;
