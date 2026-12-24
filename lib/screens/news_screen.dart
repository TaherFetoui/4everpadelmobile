import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/config/api_config.dart';
import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';
import '../widgets/admin_responsive_widgets.dart';

class NewsScreen extends StatefulWidget {
  final AuthState auth;
  final bool admin;
  const NewsScreen({super.key, required this.auth, this.admin=false});
  @override State<NewsScreen> createState()=>_NewsScreenState();
}
class _NewsScreenState extends State<NewsScreen> {
  List<Map<String,dynamic>> posts=[];
  bool loading=true, busy=false;
  String? error;
  String filter='all';
  String search='';
  @override void initState(){super.initState();load();}
  Future<void> load() async {
    if (!mounted) return;
    setState((){loading=true;error=null;});
    try {
      final r=await ApiClient.get('news.php?action=${widget.admin?'manage':'public'}',token:widget.admin?widget.auth.token:null);
      if(mounted)setState(()=>posts=List<Map<String,dynamic>>.from((r['posts'] as List).map((e)=>Map<String,dynamic>.from(e))));
    } catch(e){if(mounted)setState(()=>error='$e');}
    finally{if(mounted)setState(()=>loading=false);}
  }
  void message(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
  Future<void> edit([Map<String,dynamic>? item])async{
    if(busy)return;
    final data=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>_NewsEditor(item:item??{}));
    if(data==null||!mounted)return;
    setState(()=>busy=true);
    try{await ApiClient.post('news.php?action=save',data,token:widget.auth.token);await load();message('Publication enregistrée.');}
    catch(e){message('$e');}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> remove(Map<String,dynamic> item)async{
    if(busy)return;
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Supprimer la publication ?'),content:Text('${item['title']}'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Supprimer'))]));
    if(yes!=true||!mounted)return;
    setState(()=>busy=true);
    try{await ApiClient.post('news.php?action=delete',{'id':item['id']},token:widget.auth.token);await load();message('Publication supprimée.');}catch(e){message('$e');}finally{if(mounted)setState(()=>busy=false);}
  }
  bool published(Map<String,dynamic> p)=>p['published']==true||'${p['published']}'=='1';
  String date(dynamic d)=>'${d??''}'.replaceFirst('T',' ').split('.').first;
  Widget picture(Map<String,dynamic> p)=>AspectRatio(aspectRatio:16/9,child:ClipRRect(borderRadius:BorderRadius.circular(12),child:'${p['image_path']??''}'.isEmpty?ColoredBox(color:AppColors.surface2,child:Icon(p['kind']=='event'?Icons.event_outlined:Icons.article_outlined,size:48,color:AppColors.gold)):Image.network(ApiConfig.assetUrl('${p['image_path']}'),fit:BoxFit.cover,errorBuilder:(_,__,___)=>ColoredBox(color:AppColors.surface2,child:Icon(Icons.broken_image_outlined,color:AppColors.muted)))));
  void details(Map<String,dynamic> p)=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text('${p['title']}'),content:SizedBox(width:580,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[picture(p),const SizedBox(height:12),if(p['kind']=='event')Text('Événement · ${date(p['event_at'])}'),const SizedBox(height:8),SelectableText('${p['body']}')]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Fermer'))]));
  Widget card(Map<String,dynamic> p)=>PadelCard(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[picture(p),const SizedBox(height:12),Wrap(spacing:8,runSpacing:4,children:[Text(p['kind']=='event'?'ÉVÉNEMENT':'ACTUALITÉ',style:AppTheme.bodyFont(size:11,color:AppColors.gold,weight:FontWeight.w700)),if(widget.admin)Text(published(p)?'Publié':'Brouillon',style:AppTheme.bodyFont(size:11,color:published(p)?AppColors.green:AppColors.muted))]),const SizedBox(height:5),Text('${p['title']}',style:AppTheme.bodyFont(size:18,weight:FontWeight.w800)),if(p['kind']=='event')Padding(padding:const EdgeInsets.symmetric(vertical:6),child:Text(date(p['event_at']),style:AppTheme.bodyFont(size:12,color:AppColors.muted))),Text('${p['body']}',maxLines:3,overflow:TextOverflow.ellipsis,style:AppTheme.bodyFont(size:13,color:AppColors.muted)),const SizedBox(height:10),Wrap(spacing:6,children:[TextButton(onPressed:()=>details(p),child:const Text('Lire la suite')),if(widget.admin)...[IconButton(tooltip:'Modifier',onPressed:busy?null:()=>edit(p),icon:const Icon(Icons.edit_outlined)),IconButton(tooltip:'Supprimer',onPressed:busy?null:()=>remove(p),icon:Icon(Icons.delete_outline,color:AppColors.red))]] )]));
  Widget _adminContent(List<Map<String,dynamic>> shown)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    AdminPageHeader(title:'Gestion des actualités',subtitle:'Publiez et gérez les événements et les nouvelles du club.',actions:[
      IconButton(tooltip:'Actualiser',onPressed:loading?null:load,icon:const Icon(Icons.refresh)),
      PadelButton(label:'Nouvelle publication',icon:Icons.add,small:true,onPressed:busy?null:()=>edit()),
    ]),
    const SizedBox(height:16),
    if(!loading&&error==null)AdminSummaryCards(items:[
      AdminSummaryItem(label:'Publications',value:'${posts.length}',icon:Icons.article_outlined),
      AdminSummaryItem(label:'Publiées',value:'${posts.where(published).length}',icon:Icons.public_outlined,color:AppColors.green),
      AdminSummaryItem(label:'Brouillons',value:'${posts.where((p)=>!published(p)).length}',icon:Icons.edit_note_outlined,color:AppColors.muted),
    ]) else const SizedBox.shrink(),
    const SizedBox(height:14),
    PadelCard(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      SizedBox(width:280,child:TextField(onChanged:(v)=>setState(()=>search=v),decoration:const InputDecoration(isDense:true,prefixIcon:Icon(Icons.search),hintText:'Rechercher une publication'))),
      const SizedBox(height:8),
      Wrap(spacing:8,runSpacing:8,children:[
        for(final e in {'all':'Toutes','news':'Actualités','event':'Événements','draft':'Brouillons'}.entries)
          ChoiceChip(label:Text(e.value),selected:filter==e.key,onSelected:(_)=>setState(()=>filter=e.key)),
      ]),
    ])),
    const SizedBox(height:12),
    if(loading||busy)const LinearProgressIndicator(),
    if(error!=null)PadelCard(child:Row(children:[Expanded(child:Text('Impossible de charger les actualités : $error')),TextButton(onPressed:load,child:const Text('Réessayer'))]))
    else if(!loading&&shown.isEmpty)PadelCard(child:Text('Aucune publication à afficher.',style:AppTheme.bodyFont(color:AppColors.muted)))
    else if(!loading)AdminResponsiveCardGrid(itemCount:shown.length,minCardWidth:270,itemBuilder:(_,i)=>card(shown[i])),
  ]);
  Widget _publicContent(List<Map<String,dynamic>> shown)=>Padding(
    padding:const EdgeInsets.all(20),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Wrap(spacing:12,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
        Text('Actualités & événements',style:AppTheme.displayFont(size:32)),
        IconButton(tooltip:'Actualiser',onPressed:loading?null:load,icon:const Icon(Icons.refresh)),
      ]),
      Text('Toute la vie du club 4EVER PADEL.',style:AppTheme.bodyFont(color:AppColors.muted)),
      const SizedBox(height:16),
      TextField(onChanged:(v)=>setState(()=>search=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Rechercher une publication')),
      const SizedBox(height:12),
      Wrap(spacing:8,children:[
        for(final e in {'all':'Toutes','news':'Actualités','event':'Événements'}.entries)
          ChoiceChip(label:Text(e.value),selected:filter==e.key,onSelected:(_)=>setState(()=>filter=e.key)),
      ]),
      const SizedBox(height:16),
      if(loading)const LinearProgressIndicator()
      else if(error!=null)PadelCard(child:Column(children:[Text('Impossible de charger les actualités : $error'),TextButton(onPressed:load,child:const Text('Réessayer'))]))
      else if(shown.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Text('Aucune publication à afficher.'))
      else LayoutBuilder(builder:(_,c){final n=c.maxWidth>=1000?3:c.maxWidth>=600?2:1;return Wrap(spacing:14,runSpacing:14,children:[for(final p in shown)SizedBox(width:(c.maxWidth-14*(n-1))/n,child:card(p))]);}),
    ]),
  );
  @override Widget build(BuildContext context){
    final shown=posts.where((p)=>(filter=='all'||filter==p['kind']||(filter=='draft'&&!published(p)))&&'${p['title']} ${p['body']}'.toLowerCase().contains(search.toLowerCase())).toList();
    return widget.admin
      ?AdminShell(auth:widget.auth,activeRoute:'/admin/actualites',title:'Actualités',child:_adminContent(shown))
      :PortalShell(auth:widget.auth,activeRoute:'/actualites',child:_publicContent(shown));
  }
}
class _NewsEditor extends StatefulWidget {
  final Map<String,dynamic> item;
  const _NewsEditor({required this.item});
  @override State<_NewsEditor> createState()=>_NewsEditorState();
}
class _NewsEditorState extends State<_NewsEditor>{
  final form=GlobalKey<FormState>();late TextEditingController title,body;late String kind;late bool publish;DateTime? event;Uint8List? bytes;bool remove=false;
  @override void initState(){super.initState();title=TextEditingController(text:'${widget.item['title']??''}');body=TextEditingController(text:'${widget.item['body']??''}');kind='${widget.item['kind']??'news'}';publish='${widget.item['published']}'=='1'||widget.item['published']==true;event=DateTime.tryParse('${widget.item['event_at']??''}');}
  @override void dispose(){title.dispose();body.dispose();super.dispose();}
  String fmt(DateTime d){String t(int i)=>i.toString().padLeft(2,'0');return '${d.year}-${t(d.month)}-${t(d.day)} ${t(d.hour)}:${t(d.minute)}';}
  Future<void> pick()async{try{final f=await ImagePicker().pickImage(source:ImageSource.gallery);if(f==null)return;final b=await f.readAsBytes();if(b.length>2097152)throw Exception('Image : 2 Mo maximum.');if(mounted)setState((){bytes=b;remove=false;});}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}
  Future<void> pickDate()async{final base=event??DateTime.now();final d=await showDatePicker(context:context,initialDate:base,firstDate:DateTime(2000),lastDate:DateTime(2100));if(d==null||!mounted)return;final t=await showTimePicker(context:context,initialTime:TimeOfDay.fromDateTime(base));if(t!=null&&mounted)setState(()=>event=DateTime(d.year,d.month,d.day,t.hour,t.minute));}
  @override Widget build(BuildContext context)=>AlertDialog(title:Text(widget.item.isEmpty?'Nouvelle publication':'Modifier la publication'),content:SizedBox(width:530,child:SingleChildScrollView(child:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
    if(bytes!=null)Image.memory(bytes!,height:150,fit:BoxFit.contain)else if(!remove&&'${widget.item['image_path']??''}'.isNotEmpty)Image.network(ApiConfig.assetUrl('${widget.item['image_path']}'),height:150,errorBuilder:(_,__,___)=>const Icon(Icons.broken_image)),
    Wrap(children:[TextButton.icon(onPressed:pick,icon:const Icon(Icons.image_outlined),label:const Text('Importer une affiche')),TextButton(onPressed:()=>setState((){bytes=null;remove=true;}),child:const Text('Retirer'))]),
    DropdownButtonFormField<String>(initialValue:kind,decoration:const InputDecoration(labelText:'Type'),items:const [DropdownMenuItem(value:'news',child:Text('Actualité')),DropdownMenuItem(value:'event',child:Text('Événement'))],onChanged:(v)=>setState(()=>kind=v??'news')),
    const SizedBox(height:12),TextFormField(controller:title,maxLength:160,decoration:const InputDecoration(labelText:'Titre'),validator:(v)=>(v??'').trim().isEmpty?'Titre requis':null),TextFormField(controller:body,maxLength:10000,maxLines:6,decoration:const InputDecoration(labelText:'Contenu'),validator:(v)=>(v??'').trim().isEmpty?'Contenu requis':null),
    if(kind=='event')FormField<DateTime>(validator:(_)=>event==null?'Date requise':null,builder:(state)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[TextButton.icon(onPressed:()async{await pickDate();state.didChange(event);},icon:const Icon(Icons.event),label:Text(event==null?'Choisir la date et l’heure':fmt(event!))),if(state.hasError)Text(state.errorText!,style:TextStyle(color:AppColors.red))])),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Publier sur le site'),subtitle:Text(publish?'Visible publiquement':'Enregistrer en brouillon'),value:publish,onChanged:(v)=>setState(()=>publish=v))])))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),PadelButton(label:'Enregistrer',small:true,onPressed:(){if(!form.currentState!.validate())return;Navigator.pop(context,<String,dynamic>{if(widget.item['id']!=null)'id':widget.item['id'],'title':title.text.trim(),'body':body.text.trim(),'kind':kind,'published':publish?1:0,if(event!=null)'event_at':fmt(event!),if(bytes!=null)'image_base64':base64Encode(bytes!),if(remove)'remove_image':true});})]);
}
