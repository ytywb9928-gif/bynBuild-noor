import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';

const apiBase = String.fromEnvironment('API_BASE', defaultValue: 'http://10.0.2.2:8000');
const green = Color(0xFF087F5B);

void main() => runApp(const NoorApp());

class Api {
  static String? token;
  static Map<String, String> get headers => {if (token != null) 'Authorization': 'Bearer $token'};
  static Future<Map<String, dynamic>> request(String path, {String method = 'GET', Map<String, dynamic>? body}) async {
    final uri = Uri.parse('$apiBase$path');
    final req = http.Request(method, uri)..headers.addAll({...headers, if (body != null) 'Content-Type': 'application/json'});
    if (body != null) req.body = jsonEncode(body);
    final res = await http.Response.fromStream(await req.send());
    final data = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) throw Exception(data['detail'] ?? 'حدث خطأ في الاتصال');
    return data;
  }
}

class NoorApp extends StatelessWidget {
  const NoorApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'NOOR', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: green), scaffoldBackgroundColor: const Color(0xFFF7FAF8), useMaterial3: true, fontFamily: 'Roboto'),
    supportedLocales: const [Locale('ar'), Locale('en'), Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const Directionality(textDirection: TextDirection.rtl, child: Gate()),
  );
}

class Gate extends StatefulWidget { const Gate({super.key}); @override State<Gate> createState() => _GateState(); }
class _GateState extends State<Gate> {
  bool loading = true;
  @override void initState() { super.initState(); _init(); }
  Future<void> _init() async { final p = await SharedPreferences.getInstance(); Api.token = p.getString('token'); if (mounted) setState(() => loading = false); }
  @override Widget build(BuildContext context) => loading ? const Scaffold(body: Center(child: CircularProgressIndicator())) : Api.token == null ? const AuthPage() : const HomePage();
}

class AuthPage extends StatefulWidget { const AuthPage({super.key}); @override State<AuthPage> createState() => _AuthPageState(); }
class _AuthPageState extends State<AuthPage> {
  final email = TextEditingController(), password = TextEditingController(), username = TextEditingController();
  bool register = false, busy = false;
  Future<void> submit() async {
    setState(() => busy = true);
    try {
      final d = await Api.request(register ? '/auth/register' : '/auth/login', method: 'POST', body: register ? {'email': email.text.trim(), 'username': username.text.trim(), 'password': password.text} : {'email': email.text.trim(), 'password': password.text});
      Api.token = d['access_token']; final p = await SharedPreferences.getInstance(); await p.setString('token', Api.token!);
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomePage()));
    } catch (e) { if (mounted) _message(e.toString()); } finally { if (mounted) setState(() => busy = false); }
  }
  void _message(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  @override Widget build(BuildContext context) => Scaffold(body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(26), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    const Icon(Icons.wb_sunny_rounded, size: 68, color: Color(0xFFC49A3A)), const SizedBox(height: 8), const Text('NOOR نُور', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: green)), const Text('تواصل يُنير حياتك | CONNECT WITH LIGHT'), const SizedBox(height: 32),
    if (register) TextField(controller: username, decoration: const InputDecoration(labelText: 'اسم المستخدم', prefixIcon: Icon(Icons.person))),
    TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'البريد الإلكتروني', prefixIcon: Icon(Icons.email))), const SizedBox(height: 12),
    TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور', prefixIcon: Icon(Icons.lock))), const SizedBox(height: 22),
    SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : submit, child: busy ? const CircularProgressIndicator() : Text(register ? 'إنشاء حساب' : 'تسجيل الدخول'))),
    TextButton(onPressed: () => setState(() => register = !register), child: Text(register ? 'لديك حساب؟ تسجيل الدخول' : 'مستخدم جديد؟ إنشاء حساب')),
    const Padding(padding: EdgeInsets.only(top: 16), child: Text('نسخة تجريبية أولية • العربية', style: TextStyle(color: Colors.grey)))
  ]))));
}

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState() => _HomePageState(); }
class _HomePageState extends State<HomePage> {
  int tab = 0; bool loading = true; List posts = []; final picker = ImagePicker();
  @override void initState() { super.initState(); refresh(); }
  Future<void> refresh() async { try { final d = await Api.request('/posts/feed'); posts = d['items'] as List; } catch (e) { _msg(e.toString()); } if (mounted) setState(() => loading = false); }
  void _msg(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  Future<void> createPost() async {
    final text = TextEditingController(); XFile? media;
    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) => Padding(padding: EdgeInsets.only(left: 20,right: 20,top: 20,bottom: MediaQuery.of(ctx).viewInsets.bottom+20), child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('منشور جديد', style: TextStyle(fontSize: 20,fontWeight: FontWeight.bold)), TextField(controller: text, maxLines: 4, decoration: const InputDecoration(hintText: 'شارك شيئاً نافعاً...')), const SizedBox(height: 12), Row(children: [TextButton.icon(onPressed: () async { final f = await picker.pickImage(source: ImageSource.gallery); if (f != null) setSheet(() => media=f); }, icon: const Icon(Icons.image), label: const Text('صورة')), TextButton.icon(onPressed: () async { final f = await picker.pickVideo(source: ImageSource.gallery); if (f != null) setSheet(() => media=f); }, icon: const Icon(Icons.video_library), label: const Text('فيديو')), if(media!=null) const Icon(Icons.check_circle,color:green)]), const SizedBox(height: 12), SizedBox(width: double.infinity, child: FilledButton(onPressed: () async { Navigator.pop(ctx); try { if(media == null) { await Api.request('/posts',method:'POST',body:{'text':text.text}); } else { final req=http.MultipartRequest('POST',Uri.parse('$apiBase/posts/media')); req.headers.addAll(Api.headers); req.fields['text']=text.text; req.files.add(await http.MultipartFile.fromPath('file',media!.path)); final r=await http.Response.fromStream(await req.send()); if(r.statusCode>=400) throw Exception(r.body); } _msg('تم إرسال المحتوى للفحص. لن يظهر قبل الموافقة.'); await refresh(); } catch(e){_msg(e.toString());} }, child: const Text('إرسال للمراجعة')))]))));
  }
  Future<void> logout() async { final p=await SharedPreferences.getInstance(); await p.remove('token'); Api.token=null; if(mounted) Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>const AuthPage())); }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Row(children:[Icon(Icons.wb_sunny,color:Color(0xFFC49A3A)),SizedBox(width:8),Text('NOOR',style:TextStyle(fontWeight:FontWeight.bold,color:green))]), actions:[IconButton(onPressed:refresh,icon:const Icon(Icons.refresh)),IconButton(onPressed:logout,icon:const Icon(Icons.logout))]),
    body: tab==0 ? RefreshIndicator(onRefresh:refresh, child: loading?const Center(child:CircularProgressIndicator()):posts.isEmpty?ListView(children:const [SizedBox(height:150),Center(child:Text('لا توجد منشورات منشورة بعد.'))]):ListView.builder(itemCount:posts.length,itemBuilder:(c,i)=>PostCard(post:posts[i]))) : const Center(child:Text('ملفك الشخصي — قيد التوسعة في النسخة التالية')),
    floatingActionButton: FloatingActionButton.extended(onPressed:createPost,icon:const Icon(Icons.add),label:const Text('نشر')),
    bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:const [NavigationDestination(icon:Icon(Icons.home_outlined),label:'الرئيسية'),NavigationDestination(icon:Icon(Icons.person_outline),label:'حسابي')]),
  );
}

class PostCard extends StatelessWidget {
  final Map post; const PostCard({super.key,required this.post});
  @override Widget build(BuildContext context) => Card(margin:const EdgeInsets.symmetric(horizontal:12,vertical:7),clipBehavior:Clip.antiAlias, child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[const CircleAvatar(backgroundColor:Color(0xFFE3F2EC),child:Icon(Icons.person,color:green)),const SizedBox(width:10),Expanded(child:Text('@${post['username']??'noor_user'}',style:const TextStyle(fontWeight:FontWeight.bold))),const Icon(Icons.more_horiz)]),const SizedBox(height:12),Text(post['text']??''),if(post['media_url']!=null) Padding(padding:const EdgeInsets.only(top:10),child:Text('مرفق: ${post['media_type']}',style:const TextStyle(color:green))),const Divider(),Row(children:[const Icon(Icons.favorite_border),const SizedBox(width:5),Text('${post['likes']??0}'),const SizedBox(width:20),const Icon(Icons.mode_comment_outlined),const SizedBox(width:5),const Text('تعليق')])])));
}
