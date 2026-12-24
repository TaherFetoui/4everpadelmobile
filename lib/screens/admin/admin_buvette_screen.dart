import 'dart:convert';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import '../../core/config/api_config.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/portal_shell.dart';
import '../../widgets/admin_responsive_widgets.dart';

String _key() { final r=Random.secure(); return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2,'0')).join(); }
double _num(dynamic v)=>double.tryParse('$v')??0;
String _money(dynamic v)=>'${_num(v).toStringAsFixed(3)} DT';

class AdminBuvetteScreen extends StatefulWidget {
  final AuthState auth;
  const AdminBuvetteScreen({super.key,required this.auth});
  @override State<AdminBuvetteScreen> createState()=>_AdminBuvetteScreenState();
}
class _AdminBuvetteScreenState extends State<AdminBuvetteScreen>{
  Map<String,dynamic>? data; String? error; bool busy=false, loading=true; String search=''; int tab=0;
  List<Map<String,dynamic>> rows(String key)=>List<Map<String,dynamic>>.from((data?[key] as List? ?? []).map((e)=>Map<String,dynamic>.from(e as Map)));
  @override void initState(){super.initState();load();}
  Future<void> load() async {if(mounted)setState(()=>loading=true);try{final r=await ApiClient.get('buvette.php?action=manage',token:widget.auth.token);if(mounted)setState((){data=r;error=null;});}catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>loading=false);}}
  Future<void> post(String action,Map<String,dynamic> body) async {if(busy)return;setState(()=>busy=true);try{await ApiClient.post('buvette.php?action=$action',body,token:widget.auth.token);await load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}finally{if(mounted)setState(()=>busy=false);}}
  Future<bool> confirm(String title) async => await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(title),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Confirmer'))]))??false;
  Future<void> editCategory([Map<String,dynamic>? item]) async {String name='${item?['name']??''}';final result=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title:Text(item==null?'Nouvelle catégorie':'Modifier la catégorie'),content:TextFormField(initialValue:name,onChanged:(v)=>name=v,decoration:const InputDecoration(labelText:'Nom')),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(c,name),child:const Text('Enregistrer'))]));if(result!=null&&mounted)await post('save_category',{'id':item?['id']??0,'name':result});}
  Future<void> editProduct([Map<String,dynamic>? item]) async {final form=GlobalKey<FormState>();final values=<String,String>{for(final k in ['name','price_tnd','cost_tnd','stock']) k:'${item?[k]??(k=='name'?'':0)}'};String cat='${item?['category_id']??0}'; Uint8List? picture; bool remove=false;final result=await showDialog<Map<String,dynamic>>(context:context,builder:(c)=>StatefulBuilder(builder:(c,ss)=>AlertDialog(title:Text(item==null?'Nouveau produit':'Modifier le produit'),content:SizedBox(width:420,child:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[if(picture!=null) Image.memory(picture!,height:100) else if(!remove&&'${item?['image_path']??''}'.isNotEmpty) Image.network(ApiConfig.assetUrl('${item?['image_path']}'),height:100,errorBuilder:(_,__,___)=>const Icon(Icons.broken_image)),Wrap(children:[TextButton.icon(onPressed:() async {final f=await ImagePicker().pickImage(source:ImageSource.gallery);if(f==null)return;final bytes=await f.readAsBytes();if(!mounted)return;if(bytes.length>2097152){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Image : 2 Mo maximum')));return;}ss((){picture=bytes;remove=false;});},icon:const Icon(Icons.image_outlined),label:const Text('Image')),TextButton(onPressed:()=>ss((){picture=null;remove=true;}),child:const Text('Retirer'))]),for(final f in {'name':'Nom','price_tnd':'Prix de vente (DT)','cost_tnd':'Coût d’achat (DT)','stock':'Stock'}.entries) Padding(padding:const EdgeInsets.only(bottom:10),child:TextFormField(initialValue:values[f.key],decoration:InputDecoration(labelText:f.value),keyboardType:f.key=='name'?TextInputType.text:const TextInputType.numberWithOptions(decimal:true),onChanged:(v)=>values[f.key]=v,validator:(v){if(f.key=='name')return (v??'').trim().isEmpty?'Obligatoire':null;final n=f.key=='stock'?int.tryParse(v??''):double.tryParse((v??'').replaceAll(',','.'));return n==null||!n.isFinite||n<0?'Valeur invalide':null;})),DropdownButtonFormField<String>(initialValue:cat,items:[const DropdownMenuItem(value:'0',child:Text('Sans catégorie')),for(final x in rows('categories')) DropdownMenuItem(value:'${x['id']}',child:Text('${x['name']}'))],onChanged:(v)=>ss(()=>cat=v??'0'),decoration:const InputDecoration(labelText:'Catégorie'))])))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Annuler')),FilledButton(onPressed:(){if(form.currentState!.validate())Navigator.pop(c,{'id':item?['id']??0,'category_id':int.parse(cat),'name':values['name'],'price_tnd':double.parse(values['price_tnd']!.replaceAll(',','.')),'cost_tnd':double.parse(values['cost_tnd']!.replaceAll(',','.')),'stock':int.parse(values['stock']!),if(picture!=null)'image_base64':base64Encode(picture!),if(remove)'remove_image':true});},child:const Text('Enregistrer'))])));if(result!=null&&mounted)await post('save_product',result);}
  Widget _productCard(Map<String,dynamic> product) {
    final active='${product['active']}'=='1';
    final image='${product['image_path']??''}';
    final stock=_num(product['stock']);
    return PadelCard(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        ClipRRect(borderRadius:BorderRadius.circular(10),child:SizedBox(width:52,height:52,child:image.isEmpty?ColoredBox(color:AppColors.surface2,child:Icon(Icons.local_cafe_outlined,color:AppColors.gold)):Image.network(ApiConfig.assetUrl(image),fit:BoxFit.cover,errorBuilder:(_,__,___)=>ColoredBox(color:AppColors.surface2,child:Icon(Icons.local_cafe_outlined,color:AppColors.muted))))),
        const SizedBox(width:10),Expanded(child:Text('${product['name']}',maxLines:2,overflow:TextOverflow.ellipsis,style:AppTheme.bodyFont(weight:FontWeight.w800,size:15))),
      ]),
      const SizedBox(height:10),
      Text('${product['category_name']??'Sans catégorie'} · Stock : ${product['stock']}',style:AppTheme.bodyFont(size:12,color:AppColors.muted)),
      const SizedBox(height:4),
      Wrap(spacing:12,runSpacing:4,children:[
        Text(_money(product['price_tnd']),style:AppTheme.bodyFont(weight:FontWeight.w700,color:AppColors.gold)),
        Text(stock<=5&&active?'Stock faible':active?'Actif':'Archivé',style:AppTheme.bodyFont(size:12,color:stock<=5&&active?AppColors.red:active?AppColors.green:AppColors.muted,weight:FontWeight.w700)),
      ]),
      const SizedBox(height:8),
      Wrap(spacing:6,children:[
        TextButton.icon(onPressed:busy?null:()=>editProduct(product),icon:const Icon(Icons.edit_outlined),label:const Text('Modifier')),
        TextButton.icon(onPressed:busy?null:() async {if(await confirm('Modifier la visibilité du produit ?'))await post('toggle_product',{'id':product['id']});},icon:const Icon(Icons.archive_outlined),label:const Text('Visibilité')),
      ]),
    ]));
  }
  Widget _categoryCard(Map<String,dynamic> category)=>PadelCard(padding:const EdgeInsets.symmetric(horizontal:14,vertical:10),child:Row(children:[
    Icon(Icons.category_outlined,color:AppColors.gold),const SizedBox(width:10),Expanded(child:Text('${category['name']}',style:AppTheme.bodyFont(weight:FontWeight.w700))),
    IconButton(tooltip:'Modifier',onPressed:busy?null:()=>editCategory(category),icon:const Icon(Icons.edit_outlined)),
    IconButton(tooltip:'Supprimer',onPressed:busy?null:() async {if(await confirm('Supprimer cette catégorie ?'))await post('delete_category',{'id':category['id']});},icon:const Icon(Icons.delete_outline)),
  ]));
  Widget _saleCard(Map<String,dynamic> sale){
    final paid=sale['paid_at']!=null;
    return PadelCard(padding:const EdgeInsets.all(14),child:Row(children:[
      Container(width:38,height:38,decoration:BoxDecoration(color:(paid?AppColors.green:AppColors.red).withValues(alpha:.1),borderRadius:BorderRadius.circular(10)),child:Icon(paid?Icons.check_circle_outline:Icons.pending_outlined,color:paid?AppColors.green:AppColors.red)),
      const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('${sale['product_name']} × ${sale['quantity']}',style:AppTheme.bodyFont(weight:FontWeight.w700)),
        Text('${sale['created_at']} · ${paid?'Réglé':'À régler'}',style:AppTheme.bodyFont(size:11,color:AppColors.muted)),
      ])),
      Text(_money(_num(sale['quantity'])*_num(sale['unit_price'])),style:AppTheme.bodyFont(weight:FontWeight.w700,color:paid?AppColors.green:AppColors.gold)),
    ]));
  }
  @override Widget build(BuildContext context){
    final products=rows('products'),sales=rows('sales'),categories=rows('categories');
    final lowStock=products.where((p)=>_num(p['stock'])<=5&&'${p['active']}'=='1').length;
    final filteredProducts=products.where((p)=>'${p['name']} ${p['category_name']}'.toLowerCase().contains(search)).toList();
    return AdminShell(auth:widget.auth,activeRoute:'/admin/buvette',title:'Buvette',child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      AdminPageHeader(title:'Buvette',subtitle:'Catalogue, stock et consommations.',actions:[
        IconButton(tooltip:'Actualiser',onPressed:loading?null:load,icon:const Icon(Icons.refresh)),
        PadelButton(label:'+ Produit',icon:Icons.add,small:true,onPressed:busy?null:()=>editProduct()),
        PadelButton(label:'Vente directe',small:true,secondary:true,onPressed:busy?null:() async {await showDialog<void>(context:context,builder:(_)=>BuvetteBillDialog(auth:widget.auth));if(mounted)await load();}),
      ]),
      const SizedBox(height:16),
      if(loading&&data==null)const Center(child:Padding(padding:EdgeInsets.all(32),child:CircularProgressIndicator()))
      else if(error!=null&&data==null)PadelCard(child:Row(children:[Expanded(child:Text('Impossible de charger la buvette : $error')),TextButton(onPressed:load,child:const Text('Réessayer'))]))
      else if(data!=null)...[
        if(loading)const LinearProgressIndicator() else const SizedBox.shrink(),
        if(error!=null)PadelCard(child:Text(error!)) else const SizedBox.shrink(),
        AdminSummaryCards(items:[
          AdminSummaryItem(label:'Produits',value:'${products.length}',icon:Icons.inventory_2_outlined),
          AdminSummaryItem(label:'Stock faible',value:'$lowStock',icon:Icons.warning_amber_outlined,color:lowStock>0?AppColors.red:AppColors.green),
          AdminSummaryItem(label:'Consommations ouvertes',value:'${sales.where((p)=>p['paid_at']==null).length}',icon:Icons.pending_actions_outlined,color:AppColors.red),
        ]),
        const SizedBox(height:14),
        Wrap(spacing:8,runSpacing:8,children:[
          for(int i=0;i<3;i++)ChoiceChip(label:Text(['Produits (${products.length})','Catégories (${categories.length})','Historique (${sales.length})'][i]),selected:tab==i,onSelected:(_)=>setState(()=>tab=i)),
        ]),
        const SizedBox(height:12),
        if(tab==0)...[
          PadelCard(padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:TextField(onChanged:(v)=>setState(()=>search=v.toLowerCase()),decoration:const InputDecoration(border:InputBorder.none,prefixIcon:Icon(Icons.search),hintText:'Rechercher un produit'))),
          const SizedBox(height:10),
          if(filteredProducts.isEmpty)PadelCard(child:Text('Aucun produit trouvé.',style:AppTheme.bodyFont(color:AppColors.muted)))
          else AdminResponsiveCardGrid(itemCount:filteredProducts.length,minCardWidth:270,itemBuilder:(_,i)=>_productCard(filteredProducts[i])),
        ] else if(tab==1)...[
          Align(alignment:Alignment.centerLeft,child:PadelButton(label:'+ Catégorie',small:true,onPressed:busy?null:()=>editCategory())),
          const SizedBox(height:10),
          if(categories.isEmpty)PadelCard(child:Text('Aucune catégorie.',style:AppTheme.bodyFont(color:AppColors.muted)))
          else AdminResponsiveCardGrid(itemCount:categories.length,minCardWidth:250,itemBuilder:(_,i)=>_categoryCard(categories[i])),
        ] else if(sales.isEmpty)
          PadelCard(child:Text('Aucune consommation enregistrée.',style:AppTheme.bodyFont(color:AppColors.muted)))
        else AdminResponsiveList<Map<String,dynamic>>(items:sales,cardBuilder:_saleCard,wideBuilder:(items)=>PadelCard(padding:EdgeInsets.zero,child:Column(children:[
          for(int i=0;i<items.length;i++)...[
            ListTile(title:Text('${items[i]['product_name']} × ${items[i]['quantity']}'),subtitle:Text('${items[i]['created_at']} · ${items[i]['paid_at']==null?'À régler':'Réglé'}'),trailing:Text(_money(_num(items[i]['quantity'])*_num(items[i]['unit_price'])))),
            if(i<items.length-1)const Divider(height:1),
          ],
        ]))),
      ],
    ]));
  }
}

class BuvetteBillDialog extends StatefulWidget {
 final AuthState auth; final Map<String,dynamic>? player; final bool prepaid; final bool allowToken;
 const BuvetteBillDialog({super.key,required this.auth,this.player,this.prepaid=false,this.allowToken=true});
 @override State<BuvetteBillDialog> createState()=>_BuvetteBillDialogState();
}
class _BuvetteBillDialogState extends State<BuvetteBillDialog>{
 List<dynamic> products=[],lines=[]; String? selected,error; int qty=1; bool busy=false,loading=true; String requestKey=_key();
 bool get direct=>widget.player==null;
 int get playerId=>int.tryParse('${widget.player?['id']}')??0;
 bool get matchPaid=>widget.prepaid||'${widget.player?['paid']}'=='1';
 Widget _productImage(Map<String,dynamic> product){final image='${product['image_path']??''}';return ClipRRect(borderRadius:BorderRadius.circular(6),child:SizedBox(width:36,height:36,child:image.isEmpty?ColoredBox(color:AppColors.surface2,child:Icon(Icons.local_cafe_outlined,size:18,color:AppColors.gold)):Image.network(ApiConfig.assetUrl(image),fit:BoxFit.cover,errorBuilder:(_,__,___)=>ColoredBox(color:AppColors.surface2,child:Icon(Icons.broken_image_outlined,size:18,color:AppColors.muted)))));}
 double get pending=>lines.where((l)=>l['paid_at']==null).fold<double>(0,(a,l)=>a+_num(l['quantity'])*_num(l['unit_price']));
 @override void initState(){super.initState();load();}
 Future<void> load() async{try{final r=await ApiClient.get(direct?'buvette.php?action=manage':'buvette.php?action=bill&player_id=$playerId',token:widget.auth.token);if(mounted)setState((){products=(r['products'] as List? ?? []).where((p)=>'${p['active']}'=='1'&&_num(p['stock'])>0).toList();lines=r['lines'] as List? ?? [];if(!products.any((p)=>'${p['id']}'==selected))selected=null;loading=false;error=null;});}catch(e){if(mounted)setState((){error='$e';loading=false;});}}
 Future<void> run(Future<void> Function() f) async {if(busy)return;setState(()=>busy=true);try{await f();}catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> add() async {if(selected==null)return;await run(() async {await ApiClient.post('buvette.php?action=add_line',{'player_id':playerId,'product_id':int.parse(selected!),'quantity':qty,'request_key':requestKey},token:widget.auth.token);requestKey=_key();await load();});}
 Future<void> settle(String mode) async {await run(() async {await ApiClient.post('admin.php?action=update_payment',{'player_id':playerId,'payment_method':mode,'settle_buvette':true,'buvette_expected_millimes':(pending*1000).round(),'buvette_expected_match_paid':matchPaid?1:0},token:widget.auth.token);if(mounted)Navigator.pop(context);});}
 @override Widget build(BuildContext context){final match=matchPaid?0.0:_num(widget.player?['amount_due']);return AlertDialog(title:Text(direct?'Vente directe · Espèces':(widget.allowToken?'Facture · J${widget.player?['player_slot']}':'Facture · Réservation')),content:SizedBox(width:520,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[if(error!=null) TextButton(onPressed:busy?null:load,child:Text(error!)),if(loading) const Center(child:CircularProgressIndicator()) else ...[DropdownButtonFormField<String>(key:ValueKey(selected),initialValue:selected,isExpanded:true,items:[for(final p in products) DropdownMenuItem(value:'${p['id']}',child:Row(children:[_productImage(Map<String,dynamic>.from(p)),const SizedBox(width:8),SizedBox(width:MediaQuery.of(context).size.width*.55,child:Text('${p['name']} - ${_money(p['price_tnd'])} (${p['stock']})',overflow:TextOverflow.ellipsis))]))],onChanged:busy?null:(v)=>setState(()=>selected=v),decoration:const InputDecoration(labelText:'Produit')),const SizedBox(height:8),Row(children:[IconButton(onPressed:busy||qty<=1?null:()=>setState(()=>qty--),icon:const Icon(Icons.remove)),Text('$qty'),IconButton(onPressed:busy||qty>=100?null:()=>setState(()=>qty++),icon:const Icon(Icons.add)),const Spacer(),PadelButton(label:direct?'Encaisser en espèces':'Ajouter',small:true,onPressed:busy||selected==null?null:add)]),if(!direct)...[const Divider(),for(final l in lines) ListTile(dense:true,title:Text('${l['product_name']} × ${l['quantity']}'),subtitle:Text(l['paid_at']==null?'À régler':'Réglé'),trailing:Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[Text(_money(_num(l['quantity'])*_num(l['unit_price']))),if(l['paid_at']==null)IconButton(onPressed:busy?null:()=>run(() async {await ApiClient.post('buvette.php?action=remove_line',{'id':l['id']},token:widget.auth.token);await load();}),icon:const Icon(Icons.delete_outline))])),const Divider(),Text('Réservation restante : ${_money(match)}'),Text('Buvette restante : ${_money(pending)}'),Text('Total en espèces : ${_money(match+pending)}',style:AppTheme.bodyFont(size:19,weight:FontWeight.w700)),const SizedBox(height:10),if(matchPaid) PadelButton(label:'Encaisser la buvette',onPressed:busy||!lines.any((l)=>l['paid_at']==null)?null:()=>settle(widget.prepaid?'token':'${widget.player?['payment_method']}')) else ...[PadelButton(label:'Encaisser réservation + buvette',onPressed:busy?null:()=>settle('cash')),if(widget.allowToken&&_num(widget.player?['player_user_id'])>0) TextButton(onPressed:busy?null:()=>settle('token'),child:Text('1 jeton + ${_money(pending)} en espèces'))]]]]))),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(context),child:const Text('Fermer'))]);}
}
