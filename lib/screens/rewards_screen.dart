import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/services/api_client.dart';
import '../widgets/portal_shell.dart';

class RewardsScreen extends StatefulWidget {
  final AuthState auth;
  final bool admin;
  const RewardsScreen({super.key, required this.auth, this.admin = false});
  @override State<RewardsScreen> createState() => _RewardsScreenState();
}
class _RewardsScreenState extends State<RewardsScreen> {
  Map<String,dynamic> data = {};
  bool loading = true, busy = false;
  String? error;
  List<Map<String,dynamic>> rows(String key) => (data[key] as List? ?? []).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
  int number(dynamic x) => int.tryParse('$x') ?? 0;
  String get endpoint => 'rewards.php?action=';
  @override void initState(){super.initState(); if(widget.auth.isLoggedIn) load(); else loading=false;}
  Future<void> load() async {
    if(!mounted)return;
    setState((){loading=true;error=null;});
    try {final result=await ApiClient.get('$endpoint${widget.admin?'manage':'overview'}',token:widget.auth.token); if(mounted)setState(()=>data=result);}
    catch(e){if(mounted)setState(()=>error='$e');}
    finally {if(mounted)setState(()=>loading=false);}
  }
  void message(String text){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  Future<Map<String,dynamic>?> mutate(String action,Map<String,dynamic> body) async {
    if(busy)return null;
    setState(()=>busy=true);
    try {final result=await ApiClient.post('$endpoint$action',body,token:widget.auth.token);await load();return result;}
    catch(e){message('$e');return null;}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<bool> confirm(String text) async => await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Confirmation'),content:Text(text),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Confirmer'))]))??false;
  Future<void> scan() async {
    final code=await Navigator.of(context).push<String>(MaterialPageRoute(builder:(_)=>const _RewardScanner()));
    if(code==null||!mounted)return;
    if(await mutate('claim',{'code':code})!=null)message('+1 point !');
  }
  final Map<int,String> _pendingKeys={};
  Future<void> redeem(Map<String,dynamic> r) async {
    if(!await confirm('Échanger ${r['points']} points contre ${r['name']} ?')||!mounted)return;
    final id=number(r['id']);final key=_pendingKeys.putIfAbsent(id,()=>List.generate(16,(_)=>Random.secure().nextInt(256).toRadixString(16).padLeft(2,'0')).join());
    final res=await mutate('redeem',{'id':id,'request_key':key});if(res!=null){_pendingKeys.remove(id);message('Bon disponible dans Mes récompenses.');}
  }
  Future<void> generate() async {
    final count=TextEditingController(text:'1'), hours=TextEditingController(text:'24');
    final args=await showDialog<Map<String,dynamic>>(context:context,builder:(c)=>AlertDialog(title:const Text('Générer des QR codes'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:count,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Nombre (1–50)')),TextField(controller:hours,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Validité en heures (1–720)'))]),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(c,{'count':int.tryParse(count.text),'hours':int.tryParse(hours.text)}),child:const Text('Générer'))]));count.dispose();hours.dispose();if(args==null||!mounted)return;
    final res=await mutate('generate',args);if(res==null||!mounted)return;
    final codes=(res['codes'] as List).cast<String>();
    await showDialog<void>(context:context,builder:(c)=>AlertDialog(title:const Text('QR codes uniques'),content:SizedBox(width:320,child:ListView(shrinkWrap:true,children:[const Text('Conservez ces codes maintenant : ils ne sont pas récupérables.'),for(final code in codes) Column(children:[const SizedBox(height:12),QrImageView(data:code,size:200,backgroundColor:Colors.white),TextButton(onPressed:()=>Clipboard.setData(ClipboardData(text:code)),child:const Text('Copier le code'))])])),actions:[TextButton(onPressed:()=>Clipboard.setData(ClipboardData(text:codes.join('\n'))),child:const Text('Tout copier')),TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Fermer'))]));
  }
  Future<void> edit([Map<String,dynamic>? r]) async {
    String kind='${r?['kind']??'match'}';int? product=r?['product_id']==null?null:number(r?['product_id']);bool active=r==null||number(r['active'])==1;
    final name=TextEditingController(text:'${r?['name']??'Match gratuit'}'), points=TextEditingController(text:'${r?['points']??20}');
    final args=await showDialog<Map<String,dynamic>>(context:context,builder:(c)=>StatefulBuilder(builder:(c,update)=>AlertDialog(title:Text(r==null?'Nouvelle récompense':'Modifier'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[DropdownButtonFormField<String>(initialValue:kind,items:const [DropdownMenuItem(value:'match',child:Text('Match gratuit')),DropdownMenuItem(value:'boutique',child:Text('Boutique')),DropdownMenuItem(value:'buvette',child:Text('Buvette'))],onChanged:(v)=>update((){kind=v!;product=null;})),if(kind=='match')TextField(controller:name,decoration:const InputDecoration(labelText:'Nom')) else DropdownButtonFormField<int>(key:ValueKey(kind),isExpanded:true,initialValue:rows(kind).any((p)=>number(p['id'])==product)?product:null,items:rows(kind).map((p)=>DropdownMenuItem(value:number(p['id']),child:Text('${p['name']}',overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>update(()=>product=v),decoration:const InputDecoration(labelText:'Produit')),TextField(controller:points,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Points requis')),SwitchListTile(value:active,onChanged:(v)=>update(()=>active=v),title:const Text('Active'))])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(c,{'id':number(r?['id']),'kind':kind,'product_id':product,'name':name.text,'points':int.tryParse(points.text),'active':active?1:0}),child:const Text('Enregistrer'))])));name.dispose();points.dispose();if(args!=null&&mounted)await mutate('save',args);
  }
  Future<void> voucherAction(String action,[String? value]) async {
    final controller=TextEditingController(text:value??'');final code=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title:Text(action=='cancel'?'Annuler et rembourser':'Valider la remise'),content:TextField(controller:controller,decoration:const InputDecoration(labelText:'Code du bon')),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Retour')),FilledButton(onPressed:()=>Navigator.pop(c,controller.text.trim()),child:const Text('Confirmer'))]));controller.dispose();if(code!=null&&mounted&&await mutate(action,{'voucher':code})!=null)message('Bon traité.');
  }
  Widget heading(String s)=>Padding(padding:const EdgeInsets.only(top:22,bottom:8),child:Text(s,style:Theme.of(context).textTheme.titleLarge));
  Widget tile(String title,String subtitle,{Widget? trailing,IconData icon=Icons.card_giftcard})=>Card(child:ListTile(leading:Icon(icon,color:const Color(0xffdcb568)),title:Text(title),subtitle:Text(subtitle),trailing:trailing));
  Widget client()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Card(child:Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('VOS POINTS • 4EVER REWARDS'),Text('${number(data['balance'])} PTS',style:const TextStyle(fontSize:40,fontWeight:FontWeight.bold,color:Color(0xffdcb568))),const Text('Jouez. Cumulez. Profitez.')] ))),const SizedBox(height:12),FilledButton.icon(onPressed:busy?null:scan,icon:const Icon(Icons.qr_code_scanner),label:const Text('Scanner un QR code')),heading('Récompenses disponibles'),if(rows('catalog').isEmpty)const Text('Aucune récompense disponible.'),for(final r in rows('catalog'))tile('${r['name']}','${r['kind']} • ${r['points']} points',trailing:TextButton(onPressed:busy||number(data['balance'])<number(r['points'])?null:()=>redeem(r),child:const Text('Échanger'))),heading('Mes récompenses'),for(final r in rows('vouchers'))Card(child:ExpansionTile(title:Text('${r['name']}'),subtitle:Text('${r['status']} • ${r['points']} pts'),children:[if(r['status']=='pending')... [QrImageView(data:'${r['voucher']}',size:180,backgroundColor:Colors.white),SelectableText('${r['voucher']}'),TextButton(onPressed:()=>Clipboard.setData(ClipboardData(text:'${r['voucher']}')),child:const Text('Copier le bon'))]])),heading('Historique des points'),for(final r in rows('history'))tile('${r['reason']}','${r['created_at']}',icon:Icons.history,trailing:Text('${number(r['amount'])>0?'+':''}${r['amount']} pts'))]);
  Widget admin()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[tile('Points distribués','${data['distributed']??0}',icon:Icons.stars),FilledButton.icon(onPressed:busy?null:generate,icon:const Icon(Icons.qr_code),label:const Text('Générer des QR codes')),OutlinedButton(onPressed:busy?null:()=>voucherAction('fulfill'),child:const Text('Valider un bon')),heading('Catalogue'),FilledButton(onPressed:busy?null:()=>edit(),child:const Text('Nouvelle récompense')),for(final r in rows('catalog'))tile('${r['name']}','${r['kind']} • ${r['points']} pts • ${number(r['active'])==1?'Active':'Inactive'}',trailing:IconButton(onPressed:busy?null:()=>edit(r),icon:const Icon(Icons.edit))),heading('Bons clients'),for(final r in rows('vouchers'))Card(child:ExpansionTile(title:Text('${r['name']} — ${r['full_name']}'),subtitle:Text('${r['status']} • ${r['points']} pts'),children:[SelectableText('${r['voucher']}'),if(r['status']=='pending')Wrap(children:[TextButton(onPressed:busy?null:()=>voucherAction('fulfill','${r['voucher']}'),child:const Text('Valider')),TextButton(onPressed:busy?null:()=>voucherAction('cancel','${r['voucher']}'),child:const Text('Rembourser'))])])),heading('Soldes clients'),for(final r in rows('accounts'))tile('${r['full_name']}','${r['balance']} points',icon:Icons.person)]);
  @override Widget build(BuildContext context){final content=Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),child:Padding(padding:const EdgeInsets.all(16),child:!widget.auth.isLoggedIn?FilledButton(onPressed:()=>context.go('/connexion'),child:const Text('Connectez-vous pour accéder aux récompenses')):loading?const Center(child:CircularProgressIndicator()):error!=null?Column(children:[Text(error!),TextButton(onPressed:load,child:const Text('Réessayer'))]):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Row(children:[Expanded(child:Text('4EVER REWARDS',style:Theme.of(context).textTheme.headlineSmall)),IconButton(onPressed:busy?null:load,icon:const Icon(Icons.refresh))]),if(busy)const LinearProgressIndicator(),widget.admin?admin():client()]))));return widget.admin?AdminShell(auth:widget.auth,activeRoute:'/admin/rewards',title:'Récompenses',child:content):PortalShell(auth:widget.auth,activeRoute:'/compte',child:content);}
}
class _RewardScanner extends StatefulWidget {const _RewardScanner();@override State<_RewardScanner> createState()=>_RewardScannerState();}
class _RewardScannerState extends State<_RewardScanner>{bool found=false;final controller=MobileScannerController(formats:[BarcodeFormat.qrCode]);@override void dispose(){controller.dispose();super.dispose();}@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Scanner votre QR code')),body:MobileScanner(controller:controller,onDetect:(capture){if(found)return;for(final b in capture.barcodes){final code=b.rawValue;if(code!=null&&code.startsWith('4EVER-RW:')){found=true;Navigator.pop(context,code);break;}}}));}
