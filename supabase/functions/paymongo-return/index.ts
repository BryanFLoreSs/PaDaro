// Redirects PayMongo HTTPS return URLs back into the PaDaro mobile app deep link.
Deno.serve((req: Request) => {
  const status = new URL(req.url).searchParams.get('status')?.toLowerCase();
  const target =
    status === 'cancel' || status === 'cancelled'
      ? 'io.supabase.padaro://payment-cancel/'
      : 'io.supabase.padaro://payment-success/';

  return new Response(null, {
    status: 302,
    headers: {
      Location: target,
      'Cache-Control': 'no-store',
    },
  });
});
