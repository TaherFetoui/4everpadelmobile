import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/config/api_config.dart';
import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';
import '../widgets/admin_responsive_widgets.dart';

class CoachesScreen extends StatefulWidget {
  final AuthState auth;
  final bool admin;
  const CoachesScreen({super.key, required this.auth, this.admin = false});
  @override
  State<CoachesScreen> createState() => _CoachesScreenState();
}
class _CoachesScreenState extends State<CoachesScreen> {
  List<Map<String,dynamic>> coaches = [], sessions = [];
  bool loading = true, showSessions = false;
  String? error;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() {loading=true;error=null;});
    try {
      final r=await ApiClient.get('coaches.php?action=${widget.admin?'manage':'public'}',token:widget.admin?widget.auth.token:null);
      if(mounted) setState(() {coaches=List<Map<String,dynamic>>.from(r['coaches']);sessions=List<Map<String,dynamic>>.from(r['sessions']);loading=false;});
    } catch(e) {if(mounted)setState((){error='$e';loading=false;});}
  }
  bool flag(dynamic v)=>v==true||'$v'=='1';
  void message(Object e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
  Future<void> edit(bool session,[Map<String,dynamic>? item]) async {
    final r=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>_CoachEditor(session:session,item:item??{},coaches:coaches));
    if(r==null||!mounted)return;
    try{await ApiClient.post('coaches.php?action=${session?'save_session':'save_coach'}',r,token:widget.auth.token);await _load();}catch(e){message(e);}
  }
  Future<void> archive(Map<String,dynamic> item) async {
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Archiver la séance ?'),content:const Text('Elle ne sera plus visible sur le site.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Annuler')),TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Archiver'))]));
    if(ok!=true||!mounted)return;
    try{await ApiClient.post('coaches.php?action=archive_session',{'id':item['id']},token:widget.auth.token);await _load();}catch(e){message(e);}
  }
  Widget photo(dynamic path,IconData icon,{double height=150,bool poster=false})=>SizedBox(height:height,width:double.infinity,child:ClipRRect(borderRadius:BorderRadius.circular(12),child:ColoredBox(color:AppColors.surface2,child:'${path??''}'.isEmpty?Icon(icon,size:40,color:AppColors.gold):Image.network(ApiConfig.assetUrl('$path'),fit:poster?BoxFit.contain:BoxFit.cover,errorBuilder:(_,__,___)=>Icon(icon,size:40,color:AppColors.muted)))));
  Widget card(Map<String,dynamic> item,bool session)=>PadelCard(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    photo(item['image_path'],session?Icons.event_outlined:Icons.person_outline,height:session?210:150,poster:session),const SizedBox(height:12),
    Text('${item[session?'title':'name']}',style:AppTheme.bodyFont(size:18,weight:FontWeight.w800)),
    Text(session?'Avec ${item['coach_name']}':item['kind']=='staff'?'Coach du club':'Coach indépendant',style:AppTheme.bodyFont(color:AppColors.gold,weight:FontWeight.w700)),
    if(session) Text('${item['starts_at']} — ${item['ends_at']}',style:AppTheme.bodyFont(size:12,color:AppColors.muted)),
    if(!session) Text('${item['specialty']??''} · ${item['experience']??''}',style:AppTheme.bodyFont(color:AppColors.muted,size:12)),
    Text('${item[session?'description':'bio']??''}',style:AppTheme.bodyFont(size:13)),
    if(widget.admin)...[const SizedBox(height:8),Text(session?(flag(item['archived'])?'Archivée':flag(item['published'])?'Publiée':'Brouillon'):(flag(item['active'])?'Actif':'Inactif'),style:AppTheme.bodyFont(size:12,color:AppColors.muted)),Wrap(spacing:8,runSpacing:6,children:[if(!session||!flag(item['archived']))PadelButton(label:'Modifier',icon:Icons.edit_outlined,small:true,secondary:true,onPressed:()=>edit(session,item)),if(session&&!flag(item['archived']))PadelButton(label:'Archiver',icon:Icons.archive_outlined,small:true,danger:true,onPressed:()=>archive(item))])]
  ]));
  Widget grid(List<Map<String,dynamic>> items,bool session)=>items.isEmpty?const Padding(padding:EdgeInsets.all(20),child:Text('Aucun élément pour le moment.')):LayoutBuilder(builder:(context,c){final count=c.maxWidth>=1000?3:c.maxWidth>=640?2:1;final width=(c.maxWidth-(count-1)*14)/count;return Wrap(spacing:14,runSpacing:14,children:[for(final item in items)SizedBox(width:width,child:card(item,session))]);});
  Widget _adminGrid(List<Map<String,dynamic>> items,bool session) {
    if(items.isEmpty)return PadelCard(child:Text(session?'Aucune séance à afficher.':'Aucun coach à afficher.',style:AppTheme.bodyFont(color:AppColors.muted)));
    return AdminResponsiveCardGrid(itemCount:items.length,minCardWidth:270,itemBuilder:(_,i)=>card(items[i],session));
  }
  Widget _adminContent() {
    final activeCoaches=coaches.where((c)=>flag(c['active'])).length;
    final publishedSessions=sessions.where((s)=>flag(s['published'])&&!flag(s['archived'])).length;
    final visibleItems=showSessions?sessions:coaches;
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      AdminPageHeader(title:'Gestion des coachs',subtitle:'Gérez les profils et les séances d’entraînement.',actions:[
        IconButton(tooltip:'Actualiser',onPressed:loading?null:_load,icon:const Icon(Icons.refresh)),
        PadelButton(label:showSessions?'Nouvelle séance':'Nouveau coach',icon:Icons.add,small:true,onPressed:()=>edit(showSessions)),
      ]),
      const SizedBox(height:16),
      if(!loading&&error==null)AdminSummaryCards(items:[
        AdminSummaryItem(label:'Coachs actifs',value:'$activeCoaches / ${coaches.length}',icon:Icons.sports_outlined,color:AppColors.green),
        AdminSummaryItem(label:'Séances',value:'${sessions.length}',icon:Icons.event_outlined),
        AdminSummaryItem(label:'Séances publiées',value:'$publishedSessions',icon:Icons.public_outlined,color:AppColors.gold),
      ]),
      const SizedBox(height:14),
      Wrap(spacing:8,runSpacing:8,children:[
        ChoiceChip(label:Text('Coachs (${coaches.length})'),selected:!showSessions,onSelected:(_)=>setState(()=>showSessions=false)),
        ChoiceChip(label:Text('Séances (${sessions.length})'),selected:showSessions,onSelected:(_)=>setState(()=>showSessions=true)),
      ]),
      const SizedBox(height:12),
      if(loading)const LinearProgressIndicator()
      else if(error!=null)PadelCard(child:Row(children:[Expanded(child:Text('Impossible de charger les coachs : $error')),TextButton(onPressed:_load,child:const Text('Réessayer'))]))
      else _adminGrid(visibleItems,showSessions),
    ]);
  }
  Widget _publicContent() => Padding(
    padding:const EdgeInsets.all(20),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Wrap(spacing:12,runSpacing:10,crossAxisAlignment:WrapCrossAlignment.center,children:[
        Text('Coachs & entraînements',style:AppTheme.displayFont(size:32)),
        IconButton(onPressed:_load,icon:const Icon(Icons.refresh)),
      ]),
      const SizedBox(height:16),
      if(loading)const Center(child:CircularProgressIndicator())
      else if(error!=null)TextButton(onPressed:_load,child:Text('Réessayer · $error'))
      else ...[
        Text('Prochaines séances',style:AppTheme.displayFont(size:24)),
        const SizedBox(height:12),
        grid(sessions,true),
        const SizedBox(height:24),
        Text('Nos coachs',style:AppTheme.displayFont(size:24)),
        const SizedBox(height:12),
        grid(coaches,false),
      ],
    ]),
  );
  @override Widget build(BuildContext context)=>widget.admin
      ?AdminShell(auth:widget.auth,activeRoute:'/admin/coachs',title:'Coachs',child:_adminContent())
      :PortalShell(auth:widget.auth,activeRoute:'/coachs',child:_publicContent());
}
class _CoachEditor extends StatefulWidget {
  final bool session;final Map<String,dynamic> item;final List<Map<String,dynamic>> coaches;
  const _CoachEditor({required this.session,required this.item,required this.coaches});
  @override State<_CoachEditor> createState()=>_CoachEditorState();
}
class _CoachEditorState extends State<_CoachEditor>{
  final form=GlobalKey<FormState>();late Map<String,TextEditingController> fields;late String kind;late bool enabled;String? coach;Uint8List? bytes;bool remove=false;
  @override void initState(){super.initState();fields={for(final k in (widget.session?['title','description','starts_at','ends_at']:['name','phone','email','specialty','experience','bio']))k:TextEditingController(text:(k.endsWith('_at')?'${widget.item[k]??''}'.split(':').take(2).join(':'):'${widget.item[k]??''}'))};kind='${widget.item['kind']??'staff'}';enabled='${widget.item[widget.session?'published':'active']??(widget.session?0:1)}'=='1';coach=widget.item['coach_id']?.toString();}
  @override void dispose(){for(final c in fields.values){c.dispose();}super.dispose();}
  Future<void> pick()async{try{final f=await ImagePicker().pickImage(source:ImageSource.gallery);if(f==null)return;final b=await f.readAsBytes();if(b.length>2097152)throw Exception('Image : 2 Mo maximum.');if(mounted)setState((){bytes=b;remove=false;});}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}
  Future<void> date(String key)async{final now=DateTime.now();final existing=DateTime.tryParse(fields[key]!.text)??now;final d=await showDatePicker(context:context,initialDate:existing,firstDate:DateTime(2000),lastDate:DateTime(2100));if(d==null||!mounted)return;final t=await showTimePicker(context:context,initialTime:TimeOfDay.fromDateTime(existing));if(t==null||!mounted)return;String two(int n)=>n.toString().padLeft(2,'0');setState(()=>fields[key]!.text='${d.year}-${two(d.month)}-${two(d.day)} ${two(t.hour)}:${two(t.minute)}');}
  @override Widget build(BuildContext context){final labels={'name':'Nom complet','phone':'Téléphone (privé)','email':'E-mail (privé)','specialty':'Spécialité','experience':'Expérience','bio':'Biographie','title':'Titre de la séance','description':'Description','starts_at':'Début','ends_at':'Fin'};final available=widget.coaches.where((c)=>'${c['active']}'=='1'||'${c['id']}'==coach).toList();return AlertDialog(title:Text(widget.session?'Séance d’entraînement':'Profil coach'),content:SizedBox(width:500,child:SingleChildScrollView(child:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
    if(bytes!=null)Image.memory(bytes!,height:130,fit:BoxFit.contain)else if(!remove&&'${widget.item['image_path']??''}'.isNotEmpty)Image.network(ApiConfig.assetUrl('${widget.item['image_path']}'),height:130,errorBuilder:(_,__,___)=>const Icon(Icons.broken_image)),
    Wrap(children:[TextButton.icon(onPressed:pick,icon:const Icon(Icons.image_outlined),label:Text(widget.session?'Choisir une affiche':'Choisir une photo')),TextButton(onPressed:()=>setState((){bytes=null;remove=true;}),child:const Text('Retirer'))]),
    if(widget.session)DropdownButtonFormField<String>(initialValue:available.any((c)=>'${c['id']}'==coach)?coach:null,decoration:const InputDecoration(labelText:'Coach'),items:[for(final c in available)DropdownMenuItem(value:'${c['id']}',child:Text('${c['name']}'))],onChanged:(v)=>setState(()=>coach=v),validator:(v)=>v==null?'Coach requis':null)else DropdownButtonFormField<String>(initialValue:kind,decoration:const InputDecoration(labelText:'Statut professionnel'),items:const [DropdownMenuItem(value:'staff',child:Text('Coach du club')),DropdownMenuItem(value:'independent',child:Text('Coach indépendant'))],onChanged:(v)=>setState(()=>kind=v??'staff')),
    for(final e in fields.entries)Padding(padding:const EdgeInsets.only(top:10),child:TextFormField(controller:e.value,readOnly:e.key.endsWith('_at'),onTap:e.key.endsWith('_at')?()=>date(e.key):null,decoration:InputDecoration(labelText:labels[e.key]),maxLines:['bio','description'].contains(e.key)?3:1,validator:(v)=>['name','title','starts_at','ends_at'].contains(e.key)&&(v??'').trim().isEmpty?'Champ requis':null)),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(widget.session?'Publier sur le site':'Coach actif'),value:enabled,onChanged:(v)=>setState(()=>enabled=v))
  ])))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),PadelButton(label:'Enregistrer',small:true,onPressed:(){if(!form.currentState!.validate())return;Navigator.pop(context,<String,dynamic>{if(widget.item['id']!=null)'id':widget.item['id'],for(final e in fields.entries)e.key:e.value.text.trim(),if(widget.session)...{'coach_id':coach,'published':enabled?1:0}else ...{'kind':kind,'active':enabled?1:0},if(bytes!=null)'image_base64':base64Encode(bytes!),if(remove)'remove_image':true});})]);}
}
