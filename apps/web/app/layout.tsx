import type {Metadata} from 'next';
import './globals.css';

export const metadata: Metadata = {
  title: 'Daqqa — Your service, in sync',
  description: 'Daqqa keeps café orders in sync from preparation to pickup.',
  manifest: '/manifest.webmanifest',
  appleWebApp: {capable: true, title: 'Daqqa'},
  icons: {
    icon: '/logo.svg',
    shortcut: '/logo.svg',
    apple: '/daqqa-mascot.png',
  },
  robots: {index: false, follow: false},
};

export default function RootLayout({children}: {children: React.ReactNode}) {
  return <html lang="ar" dir="rtl"><body>{children}</body></html>;
}
