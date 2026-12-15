import 'package:flutter/material.dart';
import 'dart:ui' show TextDirection;
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Color navy = Color(0xFF123B72);
const Color blue = Color(0xFF1769AA);
const Color green = Color(0xFF18A66A);
const wilayas = ["كل الولايات","أدرار","الشلف","الأغواط","أم البواقي","باتنة","بجاية","بسكرة","بشار","البليدة","البويرة","تمنراست","تبسة","تلمسان","تيارت","تيزي وزو","الجزائر","الجلفة","جيجل","سطيف","سعيدة","سكيكدة","سيدي بلعباس","عنابة","قالمة","قسنطينة","المدية","مستغانم","المسيلة","معسكر","ورقلة","وهران","البيض","إليزي","برج بوعريريج","بومرداس","الطارف","تندوف","تيسمسيلت","الوادي","خنشلة","سوق أهراس","تيبازة","ميلة","عين الدفلى","النعامة","عين تموشنت","غرداية","غليزان","تيميمون","برج باجي مختار","أولاد جلال","بني عباس","عين صالح","عين قزام","تقرت","جانت","المغير","المنيعة"];
const Color bg = Color(0xFFF4F7FB);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  if (url.isNotEmpty && anonKey.isNotEmpty) {
    await Supabase.initialize(url: url, anonKey: anonKey);
  }
  runApp(const SouqDzApp());
}

bool get backendReady => const String.fromEnvironment('SUPABASE_URL').isNotEmpty &&
    const String.fromEnvironment('SUPABASE_ANON_KEY').isNotEmpty;

class SouqDzApp extends StatelessWidget {
  const SouqDzApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'سوق DZ', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: blue), fontFamily: 'Arial',
      appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: navy, elevation: 0)),
    home: Directionality(textDirection: TextDirection.values.last, child: MainShell()),
  );
}

class Product {
  final String? id, sellerId;
  final String title, category, wilaya, description;
  final int price;
  final String? imageUrl;
  final bool negotiable;
  Product({this.id, this.sellerId, required this.title, required this.category,
    required this.wilaya, required this.description, required this.price,
    this.imageUrl, this.negotiable = false});
  factory Product.fromMap(Map<String, dynamic> m) {
    final images = (m['image_urls'] as List?) ?? const [];
    return Product(
      id: m['id']?.toString(), sellerId: m['seller_id']?.toString(),
      title: m['title'] ?? '', category: m['category'] ?? 'أخرى',
      wilaya: m['wilaya'] ?? '', description: m['description'] ?? '',
      price: (m['price'] as num?)?.toInt() ?? 0,
      imageUrl: images.isNotEmpty ? images.first.toString() : m['image_url']?.toString(),
      negotiable: m['is_negotiable'] == true,
    );
  }
}

final demoProducts = <Product>[
  Product(title: 'هاتف ذكي بحالة ممتازة', category: 'هواتف', wilaya: 'الشلف', description: 'هاتف مستعمل بحالة جيدة، للاستفسار تواصل مع البائع.', price: 28500),
  Product(title: 'حاسوب محمول للدراسة', category: 'إلكترونيات', wilaya: 'الجزائر', description: 'حاسوب مناسب للدراسة والاستعمال اليومي.', price: 52000),
  Product(title: 'دراجة هوائية', category: 'رياضة', wilaya: 'وهران', description: 'دراجة مستعملة ونظيفة.', price: 18000),
  Product(title: 'طاولة منزلية', category: 'المنزل', wilaya: 'تيبازة', description: 'طاولة عملية بحالة جيدة.', price: 9500),
];

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override State<MainShell> createState() => _MainShellState();
}
class _MainShellState extends State<MainShell> {
  int tab = 0;
  final search = TextEditingController();
  String category = 'الكل';
  String wilaya = 'كل الولايات';
  List<Product> products = demoProducts;
  bool loading = false;
  final categories = const ['الكل','هواتف','إلكترونيات','سيارات','عقارات','المنزل','ملابس','رياضة','خدمات'];

  @override void initState() { super.initState(); _loadProducts(); }
  Future<void> _loadProducts() async {
    if (!backendReady) return;
    setState(() => loading = true);
    try {
      final rows = await Supabase.instance.client.from('products').select().eq('status','active').order('created_at', ascending:false).limit(60);
      if (mounted) setState(() => products = rows.map<Product>((e) => Product.fromMap(e)).toList());
    } catch (_) { /* Keep the visible demo state if backend is not configured yet. */ }
    if (mounted) setState(() => loading = false);
  }

  @override Widget build(BuildContext context) {
    final pages = [ _home(), const PublishPage(), const AccountPage() ];
    return Scaffold(body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (v)=>setState(()=>tab=v),
        destinations: const [NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label:'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.add_box_outlined), selectedIcon: Icon(Icons.add_box), label:'أضف إعلان'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label:'حسابي')]),
    );
  }

  Widget _home() {
    final q = search.text.trim().toLowerCase();
    final shown = products.where((p) => (category=='الكل'||p.category==category) && (wilaya=='كل الولايات'||p.wilaya==wilaya) &&
      (q.isEmpty || p.title.toLowerCase().contains(q) || p.category.toLowerCase().contains(q))).toList();
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(18,12,18,18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[
        Row(children:[Container(width:44,height:44,decoration:BoxDecoration(color:blue,borderRadius:BorderRadius.circular(14)),child:const Icon(Icons.storefront,color:Colors.white,size:26)), const SizedBox(width:10),
          const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('سوق DZ',style:TextStyle(fontSize:23,fontWeight:FontWeight.w900,color:navy)),Text('بيع، اشترِ، واكتشف بالقرب منك',style:TextStyle(color:Colors.black54,fontSize:12))]), const Spacer(),
          IconButton(onPressed:()=>_info(context,'التنبيهات','ستظهر تنبيهات الطلبات والرسائل هنا بعد تفعيل الحساب.'),icon:const Icon(Icons.notifications_none,color:navy))]),
        const SizedBox(height:18), Container(padding:const EdgeInsets.all(17),decoration:BoxDecoration(gradient:const LinearGradient(colors:[navy,blue]),borderRadius:BorderRadius.circular(20)),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('كل ما تحتاجه في مكان واحد',style:TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.bold)),SizedBox(height:5),Text('إعلانات للبيع والشراء والخدمات في ولايتك',style:TextStyle(color:Colors.white70))])),
        const SizedBox(height:14), TextField(controller:search,onChanged:(_)=>setState((){}),decoration:InputDecoration(hintText:'ابحث عن منتج أو خدمة...',prefixIcon:const Icon(Icons.search),filled:true,fillColor:bg,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none),contentPadding:const EdgeInsets.symmetric(vertical:3))),
        const SizedBox(height:10), Row(children:[const Icon(Icons.location_on_outlined,color:green,size:19),const SizedBox(width:4),const Text('الولاية:',style:TextStyle(fontWeight:FontWeight.w600)),const SizedBox(width:8),Expanded(child:DropdownButtonFormField<String>(value:wilaya, isExpanded:true, decoration:const InputDecoration(isDense:true,border:InputBorder.none),items:wilayas.map((w)=>DropdownMenuItem(value:w,child:Text(w))).toList(),onChanged:(v)=>setState(()=>wilaya=v??wilaya)))])
      ]))),
      SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(16,16,16,8),child:Row(children:[const Text('التصنيفات',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:navy)),const Spacer(),Text('تصفح حسب النوع',style:TextStyle(color:Colors.grey.shade600,fontSize:12))]))),
      SliverToBoxAdapter(child:SizedBox(height:88,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),children:categories.map((c){final active=c==category;return GestureDetector(onTap:()=>setState(()=>category=c),child:Container(width:76,margin:const EdgeInsets.symmetric(horizontal:4),padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:active?blue:Colors.white,borderRadius:BorderRadius.circular(14),border:Border.all(color:active?blue:const Color(0xFFE5EAF1))),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(_catIcon(c),color:active?Colors.white:navy),const SizedBox(height:4),Text(c,style:TextStyle(fontSize:11,color:active?Colors.white:navy,fontWeight:FontWeight.w600),overflow:TextOverflow.ellipsis)])));}).toList()))),
      SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(16,18,16,10),child:Row(children:[const Text('أحدث الإعلانات',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:navy)),const Spacer(),if(loading)const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2))]))),
      if(shown.isEmpty) SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.all(30),child:Center(child:Text('لا توجد إعلانات مطابقة لبحثك',style:TextStyle(color:Colors.grey.shade600)))))
      else SliverPadding(padding:const EdgeInsets.fromLTRB(14,0,14,18),sliver:SliverGrid(delegate:SliverChildBuilderDelegate((context,i)=>ProductCard(product:shown[i]),childCount:shown.length),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,childAspectRatio:.78,crossAxisSpacing:10,mainAxisSpacing:10)))
    ]);
  }
}

IconData _catIcon(String c)=> switch(c){'هواتف'=>Icons.phone_android,'إلكترونيات'=>Icons.devices,'سيارات'=>Icons.directions_car,'عقارات'=>Icons.home_work,'المنزل'=>Icons.chair,'ملابس'=>Icons.checkroom,'رياضة'=>Icons.sports_soccer,'خدمات'=>Icons.handyman,_=>Icons.apps};

class ProductCard extends StatelessWidget {
  final Product product; const ProductCard({super.key,required this.product});
  @override Widget build(BuildContext context)=>InkWell(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ProductDetails(product:product))),borderRadius:BorderRadius.circular(16),child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFE9EEF4))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Container(width:double.infinity,decoration:BoxDecoration(color:const Color(0xFFEAF1F8),borderRadius:const BorderRadius.vertical(top:Radius.circular(16))),child:product.imageUrl!=null?ClipRRect(borderRadius:const BorderRadius.vertical(top:Radius.circular(16)),child:Image.network(product.imageUrl!,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Icon(Icons.image_outlined,size:48,color:blue))):const Icon(Icons.image_outlined,size:48,color:blue))),Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(product.title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13)),const SizedBox(height:5),Text('${NumberFormat('#,###','en').format(product.price)} دج',style:const TextStyle(color:green,fontWeight:FontWeight.w900,fontSize:15)),const SizedBox(height:4),Row(children:[const Icon(Icons.location_on_outlined,size:14,color:Colors.grey),Expanded(child:Text(product.wilaya,style:const TextStyle(fontSize:11,color:Colors.grey),overflow:TextOverflow.ellipsis))])]))])));
}

class ProductDetails extends StatefulWidget {
  final Product product;
  const ProductDetails({super.key, required this.product});
  @override State<ProductDetails> createState() => _ProductDetailsState();
}
class _ProductDetailsState extends State<ProductDetails> {
  bool busy = false;
  Future<void> _contact({required bool order}) async {
    if (!backendReady) { _info(context, 'قاعدة البيانات غير مربوطة', 'اربط مشروع Supabase أولاً لتفعيل الطلبات والمحادثات.'); return; }
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) { _info(context, 'سجّل الدخول أولاً', 'أنشئ حساباً أو سجّل الدخول لمتابعة العملية.'); return; }
    if (widget.product.id == null || widget.product.sellerId == null) { _info(context, 'غير متاح', 'هذا إعلان تجريبي للعرض فقط.'); return; }
    if (user.id == widget.product.sellerId) { _info(context, 'هذا إعلانك', 'لا يمكنك طلب منتج من حسابك.'); return; }
    setState(() => busy = true);
    try {
      if (order) {
        await client.from('purchase_requests').insert({
          'product_id': widget.product.id, 'buyer_id': user.id,
          'seller_id': widget.product.sellerId, 'quantity': 1,
          'agreed_price': widget.product.price, 'delivery_method': 'meetup',
          'note': 'أرغب في التواصل بخصوص هذا الإعلان.'
        });
        if (mounted) _info(context, 'تم إرسال الطلب', 'أُرسل طلب الشراء إلى البائع.');
      } else {
        final existing = await client.from('conversations').select('id')
            .eq('product_id', widget.product.id!).eq('buyer_id', user.id)
            .eq('seller_id', widget.product.sellerId!).maybeSingle();
        final row = existing ?? await client.from('conversations').insert({
          'product_id': widget.product.id, 'buyer_id': user.id,
          'seller_id': widget.product.sellerId,
        }).select('id').single();
        if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(conversationId: row['id'].toString(), title: widget.product.title)));
      }
    } catch (e) { if (mounted) _info(context, 'تعذر إكمال العملية', e.toString()); }
    if (mounted) setState(() => busy = false);
  }
  @override Widget build(BuildContext context) {
    final p = widget.product;
    return Scaffold(appBar: AppBar(title: const Text('تفاصيل الإعلان')), body: ListView(padding: const EdgeInsets.all(18), children: [
      Container(height: 230, decoration: BoxDecoration(color: const Color(0xFFEAF1F8), borderRadius: BorderRadius.circular(18)), child: p.imageUrl == null ? const Icon(Icons.image_outlined, size: 70, color: blue) : ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.network(p.imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined, size: 70, color: blue)))),
      const SizedBox(height: 18), Text(p.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: navy)),
      const SizedBox(height: 8), Text('${NumberFormat('#,###', 'en').format(p.price)} دج', style: const TextStyle(fontSize: 23, color: green, fontWeight: FontWeight.w900)),
      if (p.negotiable) const Text('السعر قابل للتفاوض', style: TextStyle(color: green)),
      const SizedBox(height: 12), Row(children: [const Icon(Icons.location_on_outlined, color: green), Text(p.wilaya), const SizedBox(width: 18), const Icon(Icons.category_outlined, color: green), Text(p.category)]),
      const Divider(height: 30), const Text('وصف الإعلان', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)), const SizedBox(height: 8), Text(p.description),
      const SizedBox(height: 24), FilledButton.icon(onPressed: busy ? null : () => _contact(order: true), icon: const Icon(Icons.shopping_bag_outlined), label: Text(busy ? 'يرجى الانتظار...' : 'إرسال طلب شراء')),
      const SizedBox(height: 10), OutlinedButton.icon(onPressed: busy ? null : () => _contact(order: false), icon: const Icon(Icons.chat_bubble_outline), label: const Text('مراسلة البائع')),
    ]));
  }
}

class ChatPage extends StatefulWidget {
  final String conversationId, title;
  const ChatPage({super.key, required this.conversationId, required this.title});
  @override State<ChatPage> createState() => _ChatPageState();
}
class _ChatPageState extends State<ChatPage> {
  final message = TextEditingController();
  bool sending = false;
  @override void dispose() { message.dispose(); super.dispose(); }
  Future<void> _send() async {
    final body = message.text.trim();
    final user = Supabase.instance.client.auth.currentUser;
    if (body.isEmpty || user == null || sending) return;
    setState(() => sending = true);
    try {
      await Supabase.instance.client.from('messages').insert({'conversation_id': widget.conversationId, 'sender_id': user.id, 'body': body});
      message.clear();
    } catch (e) { if (mounted) _info(context, 'تعذر إرسال الرسالة', e.toString()); }
    if (mounted) setState(() => sending = false);
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: Column(children: [
      Expanded(child: StreamBuilder<List<Map<String, dynamic>>>(
        stream: Supabase.instance.client.from('messages').stream(primaryKey: ['id']).eq('conversation_id', widget.conversationId).order('created_at'),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('تعذر تحميل المحادثة'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snapshot.data!;
          if (rows.isEmpty) return const Center(child: Text('ابدأ المحادثة برسالة محترمة'));
          final me = Supabase.instance.client.auth.currentUser?.id;
          return ListView.builder(reverse: false, padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (_, i) {
            final own = rows[i]['sender_id'] == me;
            return Align(alignment: own ? Alignment.centerLeft : Alignment.centerRight, child: Container(margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.all(12), constraints: const BoxConstraints(maxWidth: 290), decoration: BoxDecoration(color: own ? const Color(0xFFDDF4E8) : Colors.white, borderRadius: BorderRadius.circular(14)), child: Text(rows[i]['body']?.toString() ?? '')));
          });
        },
      )),
      SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(10), child: Row(children: [Expanded(child: TextField(controller: message, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'اكتب رسالة...', border: OutlineInputBorder()))), const SizedBox(width: 8), IconButton.filled(onPressed: sending ? null : _send, icon: const Icon(Icons.send))]))),
    ]),
  );
}

class PublishPage extends StatefulWidget { const PublishPage({super.key}); @override State<PublishPage> createState()=>_PublishPageState(); }
class _PublishPageState extends State<PublishPage>{final form=GlobalKey<FormState>();final title=TextEditingController(),price=TextEditingController(),desc=TextEditingController();String cat='هواتف',city='الشلف';bool sending=false,negotiable=false;XFile? selectedImage;final picker=ImagePicker();
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[const Text('أضف إعلانك',style:TextStyle(fontSize:25,fontWeight:FontWeight.w900,color:navy)),const SizedBox(height:6),const Text('اعرض منتجك أو خدمتك للمهتمين في الجزائر'),const SizedBox(height:20),Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18)),child:Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('معلومات الإعلان',style:TextStyle(fontWeight:FontWeight.bold,fontSize:17)),const SizedBox(height:14),_field(title,'عنوان الإعلان','مثال: هاتف بحالة ممتازة'),const SizedBox(height:12),DropdownButtonFormField(value:cat,decoration:const InputDecoration(labelText:'التصنيف',border:OutlineInputBorder()),items:['هواتف','إلكترونيات','سيارات','عقارات','المنزل','ملابس','رياضة','خدمات','أخرى'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setState(()=>cat=v??cat)),const SizedBox(height:12),_field(price,'السعر بالدينار الجزائري','مثال: 25000',number:true),const SizedBox(height:12),DropdownButtonFormField(value:city,decoration:const InputDecoration(labelText:'الولاية',border:OutlineInputBorder()),items:wilayas.skip(1).map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setState(()=>city=v??city)),const SizedBox(height:12),TextFormField(controller:desc,maxLines:4,decoration:const InputDecoration(labelText:'وصف الإعلان',hintText:'اكتب تفاصيل المنتج...',border:OutlineInputBorder()),validator:(v)=>v==null||v.trim().length<8?'اكتب وصفًا أوضح':null),
    const SizedBox(height:12),CheckboxListTile(contentPadding:EdgeInsets.zero,value:negotiable,onChanged:(v)=>setState(()=>negotiable=v??false),title:const Text('السعر قابل للتفاوض')),
    OutlinedButton.icon(onPressed:_pickImage,icon:const Icon(Icons.add_photo_alternate_outlined),label:Text(selectedImage==null?'إضافة صورة للإعلان':'تغيير الصورة')),
    if(selectedImage!=null) Padding(padding:const EdgeInsets.only(top:8),child:ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.file(File(selectedImage!.path),height:150,width:double.infinity,fit:BoxFit.cover))),
    const SizedBox(height:18),SizedBox(width:double.infinity,child:FilledButton(onPressed:sending?null:_submit,child:Text(sending?'جارٍ النشر...':'نشر الإعلان')))])))]);
  Future<void> _pickImage() async { final file=await picker.pickImage(source:ImageSource.gallery,imageQuality:82,maxWidth:1600); if(file!=null&&mounted)setState(()=>selectedImage=file); }
  Widget _field(TextEditingController c,String label,String hint,{bool number=false})=>TextFormField(controller:c,keyboardType:number?TextInputType.number:TextInputType.text,decoration:InputDecoration(labelText:label,hintText:hint,border:const OutlineInputBorder()),validator:(v){if(v==null||v.trim().isEmpty)return 'هذا الحقل مطلوب';if(number&&int.tryParse(v.trim())==null)return 'أدخل السعر بالأرقام فقط';return null;});
  Future<void> _submit() async {if(!form.currentState!.validate())return;if(!backendReady){_info(context,'إعداد قاعدة البيانات مطلوب','واجهة النشر جاهزة. لربط النشر الحقيقي، أنشئ مشروع Supabase ونفّذ ملف supabase/schema.sql ثم شغّل التطبيق بمفاتيح المشروع.');return;}if(Supabase.instance.client.auth.currentUser==null){_info(context,'سجّل الدخول أولاً','يجب تسجيل الدخول قبل نشر إعلان.');return;}setState(()=>sending=true);try{final client=Supabase.instance.client;final uid=client.auth.currentUser!.id;final urls=<String>[];if(selectedImage!=null){final path='$uid/${DateTime.now().millisecondsSinceEpoch}_${selectedImage!.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_')}';await client.storage.from('product-images').uploadBinary(path,await selectedImage!.readAsBytes(),fileOptions:FileOptions(contentType:selectedImage!.mimeType??'image/jpeg'));urls.add(client.storage.from('product-images').getPublicUrl(path));}await client.from('products').insert({'title':title.text.trim(),'category':cat,'price':int.parse(price.text),'wilaya':city,'description':desc.text.trim(),'seller_id':uid,'is_negotiable':negotiable,'image_urls':urls});if(mounted){_info(context,'تم إرسال الإعلان','تم حفظ إعلانك في قاعدة البيانات.');title.clear();price.clear();desc.clear();setState(()=>selectedImage=null);}}catch(e){if(mounted)_info(context,'تعذر النشر',e.toString());}if(mounted)setState(()=>sending=false);}
}

class AccountPage extends StatelessWidget {const AccountPage({super.key});@override Widget build(BuildContext context){final user=backendReady?Supabase.instance.client.auth.currentUser:null;return ListView(padding:const EdgeInsets.all(18),children:[const Text('حسابي',style:TextStyle(fontSize:25,fontWeight:FontWeight.w900,color:navy)),const SizedBox(height:18),Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18)),child:Column(children:[CircleAvatar(radius:34,backgroundColor:const Color(0xFFE6F0FA),child:const Icon(Icons.person,color:blue,size:35)),const SizedBox(height:12),Text(user?.email??'مرحباً بك في سوق DZ',style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold)),const SizedBox(height:5),Text(user==null?'سجّل الدخول لإدارة إعلاناتك وطلباتك':'حسابك متصل',style:const TextStyle(color:Colors.grey)),const SizedBox(height:16),SizedBox(width:double.infinity,child:FilledButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AuthPage())),child:Text(user==null?'تسجيل الدخول / إنشاء حساب':'إدارة الحساب')))])),const SizedBox(height:14),_accountTile(context,Icons.inventory_2_outlined,'إعلاناتي','إدارة المنتجات التي نشرتها', const MyProductsPage()),_accountTile(context,Icons.shopping_bag_outlined,'طلباتي','متابعة عمليات الشراء', const OrdersPage()),_accountTile(context,Icons.chat_outlined,'رسائلي','محادثاتك مع البائعين', const ConversationsPage()),_accountTile(context,Icons.favorite_border,'المفضلة','الإعلانات التي حفظتها', const FavoritesPage()),_accountTile(context,Icons.help_outline,'المساعدة','معلومات ودعم سوق DZ', const HelpPage())]);}}
Widget _accountTile(BuildContext context, IconData icon, String title, String sub, Widget page) => Container(margin: const EdgeInsets.only(bottom: 9), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: ListTile(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)), leading: Icon(icon, color: blue), title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text(sub), trailing: const Icon(Icons.chevron_left)));

class OrdersPage extends StatelessWidget { const OrdersPage({super.key}); @override Widget build(BuildContext context) => _UserRowsPage(title: 'طلباتي', table: 'purchase_requests', columns: 'id,status,quantity,agreed_price,created_at', empty: 'لا توجد طلبات بعد'); }
class MyProductsPage extends StatelessWidget { const MyProductsPage({super.key}); @override Widget build(BuildContext context) => _UserRowsPage(title: 'إعلاناتي', table: 'products', columns: 'id,title,price,status,created_at', empty: 'لم تنشر أي إعلان بعد'); }
class FavoritesPage extends StatelessWidget { const FavoritesPage({super.key}); @override Widget build(BuildContext context) => _UserRowsPage(title: 'المفضلة', table: 'favorites', columns: 'product_id,created_at', empty: 'قائمة المفضلة فارغة'); }
class ConversationsPage extends StatelessWidget { const ConversationsPage({super.key}); @override Widget build(BuildContext context) => _UserRowsPage(title: 'محادثاتي', table: 'conversations', columns: 'id,product_id,created_at', empty: 'لا توجد محادثات بعد'); }
class HelpPage extends StatelessWidget { const HelpPage({super.key}); @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('المساعدة')), body: const Padding(padding: EdgeInsets.all(20), child: Text('سوق DZ منصة للإعلانات المبوبة. تعامل بحذر، لا ترسل رموز التحقق أو كلمات المرور، وقابل البائع في مكان عام. لا تشارك عنوان منزلك الكامل.'))); }
class _UserRowsPage extends StatelessWidget {
  final String title, table, columns, empty;
  const _UserRowsPage({required this.title, required this.table, required this.columns, required this.empty});
  @override Widget build(BuildContext context) {
    final user = backendReady ? Supabase.instance.client.auth.currentUser : null;
    return Scaffold(appBar: AppBar(title: Text(title)), body: user == null ? Center(child: Text('سجّل الدخول لعرض $title')) : FutureBuilder<List<Map<String,dynamic>>>(
      future: _load(user.id), builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Text('تعذر تحميل البيانات'));
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) return Center(child: Text(empty));
        return ListView.builder(itemCount: rows.length, itemBuilder: (_, i) { final row = rows[i]; final heading = row['title'] ?? row['status'] ?? row['product_id'] ?? row['id'] ?? title; return ListTile(title: Text(heading.toString()), subtitle: Text(row.entries.where((e) => e.key != 'id' && e.value != null).map((e) => '${e.key}: ${e.value}').join(' • '))); });
      }),);
  }
  Future<List<Map<String,dynamic>>> _load(String uid) async {
    final q = Supabase.instance.client.from(table).select(columns);
    if (table == 'products') return await q.eq('seller_id', uid).order('created_at', ascending: false);
    if (table == 'purchase_requests') return await q.or('buyer_id.eq.$uid,seller_id.eq.$uid').order('created_at', ascending: false);
    if (table == 'favorites') return await q.eq('user_id', uid).order('created_at', ascending: false);
    return await q.or('buyer_id.eq.$uid,seller_id.eq.$uid').order('created_at', ascending: false);
  }
}

class AuthPage extends StatefulWidget {const AuthPage({super.key});@override State<AuthPage> createState()=>_AuthPageState();}
class _AuthPageState extends State<AuthPage>{final email=TextEditingController(),pass=TextEditingController();bool signup=false,busy=false;@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('حساب سوق DZ')),body:ListView(padding:const EdgeInsets.all(20),children:[const SizedBox(height:20),const Icon(Icons.storefront,color:blue,size:60),const SizedBox(height:18),Text(signup?'إنشاء حساب جديد':'مرحباً بعودتك',textAlign:TextAlign.center,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold,color:navy)),const SizedBox(height:22),TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'البريد الإلكتروني',border:OutlineInputBorder())),const SizedBox(height:12),TextField(controller:pass,obscureText:true,decoration:const InputDecoration(labelText:'كلمة المرور',border:OutlineInputBorder())),const SizedBox(height:18),FilledButton(onPressed:busy?_auth:null,child:Text(busy?'انتظر...':signup?'إنشاء الحساب':'تسجيل الدخول')),TextButton(onPressed:()=>setState(()=>signup=!signup),child:Text(signup?'لديك حساب؟ سجّل الدخول':'ليس لديك حساب؟ أنشئ حساباً'))]));Future<void> _auth()async{if(!backendReady){_info(context,'قاعدة البيانات غير مربوطة','أضف مفاتيح Supabase لتفعيل تسجيل الدخول.');return;}setState(()=>busy=true);try{if(signup){await Supabase.instance.client.auth.signUp(email:email.text.trim(),password:pass.text);}else{await Supabase.instance.client.auth.signInWithPassword(email:email.text.trim(),password:pass.text);}if(mounted){Navigator.pop(context);_info(context,'نجاح','تمت العملية بنجاح.');}}catch(e){if(mounted)_info(context,'تعذر إكمال العملية',e.toString());}if(mounted)setState(()=>busy=false);}}

void _info(BuildContext context,String title,String body)=>showDialog(context:context,builder:(_)=>AlertDialog(title:Text(title),content:Text(body),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('حسناً'))]));
