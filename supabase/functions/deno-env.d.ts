// Ambient type declarations for IDE / standard TypeScript checking of
// Supabase Deno Edge Functions without disabling type checking via @ts-nocheck.
declare const Deno: {
  env: {
    get(key: string): string | undefined;
  };
  serve(handler: (req: Request) => Response | Promise<Response>): void;
};

declare module "jsr:@supabase/functions-js/edge-runtime.d.ts" {}

declare module "https://esm.sh/@supabase/supabase-js@2" {
  export interface SupabaseQueryResult<T = Record<string, unknown>> {
    data: T | null;
    error: { message: string } | null;
  }

  export interface SupabaseListResult<T = Record<string, unknown>> {
    data: T[] | null;
    error: { message: string } | null;
  }

  export interface SupabaseFilterBuilder {
    select(columns?: string): SupabaseFilterBuilder;
    eq(column: string, value: unknown): SupabaseFilterBuilder;
    is(column: string, value: unknown): SupabaseFilterBuilder;
    order(column: string, options?: { ascending?: boolean }): SupabaseFilterBuilder;
    limit(count: number): Promise<SupabaseListResult>;
    maybeSingle(): Promise<SupabaseQueryResult>;
  }

  export interface SupabaseClient {
    auth: {
      getUser(): Promise<{
        data: { user: { id: string } | null } | null;
        error: { message: string } | null;
      }>;
    };
    from(table: string): SupabaseFilterBuilder;
    rpc(
      fn: string,
      params?: Record<string, unknown>,
    ): Promise<SupabaseListResult>;
  }

  export function createClient(
    supabaseUrl: string,
    supabaseKey: string,
    options?: Record<string, unknown>,
  ): SupabaseClient;
}
