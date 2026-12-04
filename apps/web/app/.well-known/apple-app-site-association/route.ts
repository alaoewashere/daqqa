// Order QR links use the browser; no native app or App Clip claims this domain.
export async function GET() {
 return Response.json({appclips:{apps:[]},applinks:{details:[]}}, {
  headers:{'Cache-Control':'public, max-age=60'}
 });
}
