import {signIn} from '../actions';
import {configured} from '@/lib/supabase';

const copy = {
 ar: {title:'أهلًا برجعتك',intro:'سجّل دخولك لإدارة طلبات مقهاك.',email:'البريد الإلكتروني',password:'كلمة المرور',submit:'دخول',footer:'حسابات الموظفين فقط. الزبون ما يحتاج حساب.',error:'تعذّر تسجيل الدخول. تأكد من بياناتك وحاول مجددًا.',setup:'إعداد قاعدة البيانات مطلوب. أضف بيانات Supabase إلى ملف البيئة.',language:'تغيير اللغة'},
 en: {title:'Welcome back',intro:'Sign in to your café workspace.',email:'Email',password:'Password',submit:'Sign in',footer:'Staff only. Customers don’t need an account.',error:'Sign-in failed. Check your credentials and try again.',setup:'Supabase setup required. Follow docs/production-setup.md.',language:'Change language'},
 tr: {title:'Tekrar hoş geldiniz',intro:'Kafenizin çalışma alanına giriş yapın.',email:'E-posta',password:'Şifre',submit:'Giriş yap',footer:'Yalnızca çalışanlar içindir. Müşterilerin hesaba ihtiyacı yoktur.',error:'Giriş başarısız. Bilgilerinizi kontrol edip tekrar deneyin.',setup:'Supabase kurulumu gerekli. docs/production-setup.md dosyasını izleyin.',language:'Dili değiştir'}
};
export default async function Login({searchParams}:{searchParams:Promise<{error?:string;lang?:string}>}) {
 const {error,lang:requested}=await searchParams;
 const lang=requested==='en'||requested==='tr'?requested:'ar';
 const t=copy[lang];
 const next=lang==='ar'?'en':lang==='en'?'tr':'ar';
 return <main className="auth-wrap" lang={lang} dir={lang==='ar'?'rtl':'ltr'}><div className="panel auth-panel">
 <div style={{display:'flex',justifyContent:'flex-end'}}><a className="button" aria-label={t.language} href={`/login?lang=${next}${error?'&error=credentials':''}`}>{next==='ar'?'العربية':next.toUpperCase()}</a></div>
 <div className="logo"><img src="/logo.svg" alt="Daqqa"/><span>daqqa.</span></div>
 <h1>{t.title}</h1><p>{t.intro}</p>
 {!configured()?<div className="notice">{t.setup}</div>:<form action={signIn}>
 <input type="hidden" name="lang" value={lang}/>
 <label htmlFor="email">{t.email}</label><input id="email" name="email" type="email" autoComplete="username" className="field" dir="ltr" required maxLength={254}/>
 <label htmlFor="password">{t.password}</label><input id="password" name="password" type="password" autoComplete="current-password" className="field" dir="ltr" required minLength={6}/>
 {error&&<p className="error" role="alert">{t.error}</p>}
 <button className="button primary full" style={{marginTop:24}}>{t.submit}</button></form>}
 <p className="small" style={{marginTop:20}}>{t.footer}</p>
 </div></main>;
}
