import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const expected = Deno.env.get("BOOKING_WEBHOOK_SECRET") ?? "";
  const supplied = req.headers.get("x-booking-webhook-secret") ?? "";
  if (!expected || supplied.length !== expected.length || supplied !== expected) return new Response("Unauthorized", { status: 401 });
  try {
    const event = await req.json(), row = event.record;
    if (!row?.id) return Response.json({ skipped: true });
    const previous = event.old_record;
    if (event.type === "UPDATE" && previous?.status === row.status && previous?.booking_date === row.booking_date && previous?.booking_time === row.booking_time) return Response.json({ skipped: true });
    const token = Deno.env.get("TELEGRAM_BOT_TOKEN"), chatId = Deno.env.get("TELEGRAM_CHAT_ID");
    if (!token || !chatId) return new Response("Telegram secrets are not configured", { status: 503 });
    const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { data: booking, error } = await supabase.from("bookings").select("client_name,phone,booking_date,booking_time,status,services(name),masters(name)").eq("id", row.id).single();
    if (error) throw error;
    const text = ["Nailsday · " + (event.type === "INSERT" ? "Новая заявка" : "Изменение записи"),"Статус: " + booking.status,"Клиент: " + booking.client_name + " · " + booking.phone,"Услуга: " + (booking.services?.name ?? "—"),"Мастер: " + (booking.masters?.name ?? "—"),"Время: " + booking.booking_date + " · " + String(booking.booking_time).slice(0,5)].join("\n");
    const response = await fetch("https://api.telegram.org/bot" + token + "/sendMessage", { method:"POST", headers:{"content-type":"application/json"}, body:JSON.stringify({chat_id:chatId,text}) });
    if (!response.ok) throw new Error("Telegram API returned " + response.status);
    return Response.json({ ok:true });
  } catch (error) { console.error("notify-booking failed",error); return new Response("Notification failed",{status:500}); }
});
