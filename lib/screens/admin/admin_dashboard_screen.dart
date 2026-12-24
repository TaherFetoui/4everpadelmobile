import 'reservation_closures.dart';
import 'admin_booking_payments_screen.dart';
import 'reservation_delete_confirmation.dart';
import 'reservation_types.dart';
import 'slot_schedule_edit.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/services/api_client.dart';
import '../../widgets/portal_shell.dart';

class AdminDashboardScreen extends StatefulWidget {
  final AuthState auth;
  final String activeRoute;
  final DateTime? initialDay;
  final VoidCallback? onShowList;
  final ValueChanged<DateTime>? onDateChanged;
  final bool embedded;
  const AdminDashboardScreen({super.key, required this.auth, this.activeRoute = "/admin", this.initialDay, this.onShowList, this.onDateChanged, this.embedded = false});
  @override
  State<AdminDashboardScreen> createState()=>_DashboardState();
}
class _DashboardState extends State<AdminDashboardScreen> {
  DateTime date=DateUtils.dateOnly(DateTime.now());
  String mode='day';
  List<dynamic> bookings=[], courts=[], slots=[];
  Set<int> hidden={};
  bool movingBooking=false; bool draggingBooking=false;
  bool editingSchedule=false; bool loading=true; String? error; int generation=0; Timer? timer;
  bool showMobileLegend=false;
  String day(DateTime d)=>DateFormat('yyyy-MM-dd').format(d);
  DateTime get first=>mode=='day'?date:mode=='week'?date.subtract(Duration(days:date.weekday-1)):DateTime(date.year,date.month,1).subtract(Duration(days:DateTime(date.year,date.month,1).weekday-1));
  int get days=>mode=='day'?1:mode=='week'?7:42;
  DateTime get last=>first.add(Duration(days:days-1));
  @override void initState(){super.initState();if(widget.initialDay!=null)date=DateUtils.dateOnly(widget.initialDay!);load();timer=Timer.periodic(const Duration(seconds:20),(_){if(!loading&&!draggingBooking&&!movingBooking)load(quiet:true);});}
  @override void dispose(){timer?.cancel();super.dispose();}
  Future<void> load({bool quiet=false}) async {
    widget.onDateChanged?.call(date); final g=++generation; if(!quiet)setState((){loading=true;error=null;});
    try {final r=await ApiClient.get('schedule.php?action=calendar_range&from=${day(first)}&to=${day(last)}',token:widget.auth.token);if(!mounted||g!=generation)return;
      setState((){bookings=List.from(r['bookings']);courts=List.from(r['courts']);slots=List.from(r['slots']);loading=false;error=null;});
    }catch(e){if(mounted&&g==generation)setState((){loading=false;error=e is ApiException?'Impossible de charger le planning (HTTP ${e.statusCode}). ${e.message}':'Impossible de charger le planning. Réessayez.';});}
  }
  void move(int n){setState(()=>date=mode=='month'?DateTime(date.year,date.month+n,1):date.add(Duration(days:n*(mode=='week'?7:1))));load();}
  int id(dynamic x)=>int.tryParse('$x')??0;
  Color courtColor(int c)=>[const Color(0xff007aff),const Color(0xff24834e),const Color(0xffbf7500),const Color(0xff9250c6)][(c-1).clamp(0,3).toInt()];
  List<dynamic> matches(DateTime d,[int? court])=>bookings.where((b)=>'${b['starts_at']}'.startsWith(day(d))&&!hidden.contains(id(b['court_id']))&&(court==null||id(b['court_id'])==court)).toList();
  String hour(dynamic b)=>'${b['starts_at']}'.substring(11,16);
  Future<void> openBooking(DateTime d,{int? courtId,String? startTime}) async {
    final created=await showAdminBookingDialog(context,auth:widget.auth,date:d,courtId:courtId,startTime:startTime);
    if(created==true&&mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Réservation créée avec succès.')));await load();}
  }
  Future<void> manageClosures() async {await showReservationClosures(context,token:widget.auth.token,date:date,courts:courts);if(mounted)await load();}
  Future<void> createFromSlot(DateTime d,dynamic s)=>openBooking(d,courtId:id(s['court_id']),startTime:'${s['start']}');
  void details(dynamic b) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${reservationName(b)}'),
        content: Text(
          '${reservationLabel(b)} · ${b['court_name']}\n'
          '${b['starts_at']} – ${b['ends_at']}\n'
          '${b['paid_players']}/${payerCount(b)} réglés\n'
          '${b['paid_amount']} / ${b['total_amount_tnd']} TND',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
          if (widget.auth.canCancelReservations)
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                deleteBooking(b);
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Supprimer'),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
            ),
          if (widget.auth.can('payments'))
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.go('/admin/paiement?booking_id=${b['id']}');
              },
              child: const Text('Paiements'),
            ),
        ],
      ),
    );
  }

  Future<void> deleteBooking(dynamic booking) async {
    if (!widget.auth.canCancelReservations) return;
    final bookingId = id(booking['id']);
    if (bookingId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Identifiant de réservation invalide.')),
      );
      return;
    }
    if (!await confirmReservationDeletion(context) || !mounted) return;
    try {
      await ApiClient.post(
        'admin.php?action=cancel_booking',
        {'booking_id': bookingId},
        token: widget.auth.token,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Réservation supprimée.')),
      );
      await load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Suppression impossible : $e')),
      );
    }
  }
  // Native Flutter drag/drop: shared by the dashboard and reservations calendar.
  Future<void> relocate(dynamic b, DateTime d, int court, String time) async {
    if (!mounted || movingBooking || !widget.auth.can('reservations')) return;
    if (id(b['court_id']) == court && '${b['starts_at']}'.startsWith(day(d)) && hour(b) == time) return;
    setState(() => movingBooking = true);
    try {
      await ApiClient.post('move_booking.php', {
        'booking_id': id(b['id']), 'court_id': court, 'day': day(d),
        'start_time': time, 'expected_start': '${b['starts_at']}',
        'expected_court': id(b['court_id']),
      }, token: widget.auth.token);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Réservation déplacée.')));
      await load(quiet: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Déplacement refusé : $e')));
      await load(quiet: true);
    } finally {
      if (mounted) setState(() => movingBooking = false);
    }
  }
  Widget draggableBooking(dynamic b, Widget child) {
    if (!widget.auth.can('reservations')) return child;
    final data = Map<String, dynamic>.from(b as Map);
    return Draggable<Map<String, dynamic>>(
      data: data, dragAnchorStrategy: pointerDragAnchorStrategy, maxSimultaneousDrags: movingBooking ? 0 : 1,
      onDragStarted: () { if (mounted) setState(() => draggingBooking = true); },
      onDragEnd: (_) { if (mounted) setState(() => draggingBooking = false); },
      feedback: Material(elevation: 8, borderRadius: BorderRadius.circular(9),
        child: SizedBox(width: 220, child: Padding(padding: const EdgeInsets.all(12),
          child: Text('${hour(b)} · ${reservationName(b)}', style: const TextStyle(fontWeight: FontWeight.bold))))),
      childWhenDragging: Opacity(opacity: .35, child: child),
      child: MouseRegion(cursor: SystemMouseCursors.grab, child: child),
    );
  }
  bool canDrop(Map<String, dynamic> b, dynamic s) {
    if (movingBooking || !widget.auth.can('reservations') || s['closure_reason'] != null) return false;
    final cid = id(s['court_id']);
    if (!courts.any((c) => id(c['id']) == cid && (c['active'] == true || id(c['active']) == 1))) return false;
    final start = DateTime.tryParse("${s['day']} ${s['start']}:00");
    final oldStart = DateTime.tryParse('${b['starts_at']}');
    final oldEnd = DateTime.tryParse('${b['ends_at']}');
    if (start == null || oldStart == null || oldEnd == null) return false;
    final end = start.add(oldEnd.difference(oldStart));
    return !bookings.any((other) {
      if (id(other['id']) == id(b['id']) || id(other['court_id']) != cid) return false;
      final a = DateTime.tryParse('${other['starts_at']}');
      final z = DateTime.tryParse('${other['ends_at']}');
      return a != null && z != null && a.isBefore(end) && z.isAfter(start);
    });
  }
  Widget dropSlot(dynamic s, Widget child) {
    return DragTarget<Map<String, dynamic>>(
      onWillAcceptWithDetails: (details) => canDrop(details.data, s),
      onAcceptWithDetails: (details) {
        final d = DateTime.tryParse('${s['day']}');
        if (d != null) relocate(details.data, d, id(s['court_id']), '${s['start']}');
      },
      builder: (context, candidates, rejected) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(9),
          border: candidates.isNotEmpty ? Border.all(color: Colors.green, width: 3) : null),
        child: child),
    );
  }
  Widget dropDate(DateTime d, Widget child) => DragTarget<Map<String, dynamic>>(
    onWillAcceptWithDetails: (_) => !movingBooking && widget.auth.can('reservations'),
    onAcceptWithDetails: (details) => relocate(details.data, d, id(details.data['court_id']), hour(details.data)),
    builder: (context, candidates, rejected) => DecoratedBox(position: DecorationPosition.foreground,
      decoration: BoxDecoration(border: candidates.isNotEmpty ? Border.all(color: Colors.green, width: 3) : null), child: child),
  );
  Widget event(dynamic b) {
    final card = draggableBooking(b, _eventContent(b));
    if (!widget.auth.canCancelReservations || mode == 'month') return card;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        card,
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            tooltip: 'Supprimer la réservation',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            style: IconButton.styleFrom(
              backgroundColor: Colors.black54,
              foregroundColor: Colors.redAccent,
            ),
            onPressed: () => deleteBooking(b),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
          ),
        ),
      ],
    );
  }

  Widget _eventContent(dynamic b) {
    final c = reservationColors[b['reservation_type']] ??
        courtColor(id(b['court_id']));
    final reserveDeleteSpace =
        widget.auth.canCancelReservations && mode != 'month' ? 32.0 : 5.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: c.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(5),
        child: InkWell(
          onTap: () => details(b),
          child: Padding(
            padding: EdgeInsets.fromLTRB(5, 5, reserveDeleteSpace, 5),
            child: Row(
              children: [
                Container(width: 3, height: 22, color: c),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${hour(b)} · T${b['court_id']} ${reservationLabel(b)} · ${reservationName(b)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : c,
                    ),
                  ),
                ),
                Icon(
                  id(b['paid_players']) >= payerCount(b)
                      ? Icons.check_circle_outline
                      : Icons.schedule,
                  size: 12,
                  color: c,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  Widget cell(DateTime d,{int? court,bool month=false}) => dropDate(d, _cellContent(d,court:court,month:month));
  Widget _cellContent(DateTime d,{int? court,bool month=false}){final items=matches(d,court);final theme=Theme.of(context);return Container(decoration:BoxDecoration(border:Border.all(color:theme.dividerColor.withValues(alpha:.45)),color:day(d)==day(DateTime.now())?const Color(0xff007aff).withValues(alpha:.06):null),padding:const EdgeInsets.all(5),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[if(court==null)InkWell(onTap:(){setState((){date=d;mode='day';});load();},child:Padding(padding:const EdgeInsets.all(3),child:Text(month?'${d.day}':'${['Lun','Mar','Mer','Jeu','Ven','Sam','Dim'][d.weekday-1]} ${d.day}',style:const TextStyle(fontWeight:FontWeight.w600,fontSize:12)))),...items.take(month?4:100).map(event),if(month&&items.length>4)TextButton(onPressed:(){setState((){date=d;mode='day';});load();},child:Text('+${items.length-4}')),if(!month)TextButton(onPressed:()=>openBooking(d,courtId:court),child:const Text('+ Réserver',style:TextStyle(fontSize:11)))]));}
  @override Widget build(BuildContext context){
    final isMobile=MediaQuery.sizeOf(context).width<600;
    final content=Builder(builder:(context){final theme=Theme.of(context);final metrics=[_metric('Réservations','${bookings.length}',Icons.event_available_outlined),_metric('Créneaux libres','${slots.where((s)=>s['bookable']==true).length}',Icons.calendar_today_outlined),_metric('Matchs réglés','${bookings.where((b)=>id(b['paid_players'])>=payerCount(b)).length}',Icons.payments_outlined),_metric('À régler','${bookings.where((b)=>id(b['paid_players'])<payerCount(b)).length}',Icons.schedule)];return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    if(isMobile)...[
      Row(children:[Expanded(child:Text('Planning des terrains',style:theme.textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800,letterSpacing:-.5))),FilledButton.icon(onPressed:()=>openBooking(date),icon:const Icon(Icons.add,size:17),label:const Text('Réserver'),style:FilledButton.styleFrom(visualDensity:VisualDensity.compact,padding:const EdgeInsets.symmetric(horizontal:12)))]),
      const SizedBox(height:10),
      Wrap(spacing:8,runSpacing:8,children:[if(widget.onShowList!=null)OutlinedButton.icon(onPressed:widget.onShowList,icon:const Icon(Icons.view_list,size:16),label:const Text('Vue liste')),if(widget.auth.can('settings'))OutlinedButton.icon(onPressed:()=>context.go('/admin/reglages'),icon:const Icon(Icons.schedule,size:16),label:const Text('Horaires')),OutlinedButton.icon(onPressed:manageClosures,icon:const Icon(Icons.event_busy_outlined,size:16),label:const Text('Fermetures'))]),
    ]else Wrap(spacing:8,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[Text('Planning des terrains',style:theme.textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800,letterSpacing:-.5)),if(widget.onShowList!=null)OutlinedButton.icon(onPressed:widget.onShowList,icon:const Icon(Icons.view_list,size:16),label:const Text('Vue liste'),style:OutlinedButton.styleFrom(visualDensity:VisualDensity.compact)),if(widget.auth.can('settings'))OutlinedButton.icon(onPressed:()=>context.go('/admin/reglages'),icon:const Icon(Icons.schedule,size:16),label:const Text('Horaires'),style:OutlinedButton.styleFrom(visualDensity:VisualDensity.compact)),OutlinedButton.icon(onPressed:manageClosures,icon:const Icon(Icons.event_busy_outlined,size:16),label:const Text('Fermetures')),FilledButton.icon(onPressed:()=>openBooking(date),icon:const Icon(Icons.add,size:17),label:const Text('Créer une réservation'),style:FilledButton.styleFrom(visualDensity:VisualDensity.compact))]),
    SizedBox(height:isMobile?10:6),
    if(!loading&&error==null) LayoutBuilder(builder:(context,box){final n=isMobile?2:box.maxWidth>=760?4:box.maxWidth>=300?2:1;final gap=isMobile?8.0:6.0;return Wrap(spacing:gap,runSpacing:gap,children:[for(final card in metrics)SizedBox(width:(box.maxWidth-gap*(n-1))/n,child:card)]);}),SizedBox(height:isMobile?10:4),
    if(isMobile)...[
      SizedBox(width:double.infinity,child:SegmentedButton<String>(segments:const [ButtonSegment(value:'day',label:Text('Jour')),ButtonSegment(value:'week',label:Text('Semaine')),ButtonSegment(value:'month',label:Text('Mois'))],selected:{mode},showSelectedIcon:false,onSelectionChanged:(value){setState(()=>mode=value.first);load();})),
      const SizedBox(height:6),
      Row(children:[IconButton(visualDensity:VisualDensity.compact,tooltip:'Précédent',onPressed:()=>move(-1),icon:const Icon(Icons.chevron_left)),Expanded(child:TextButton(onPressed:()async{final d=await showDatePicker(context:context,initialDate:date,firstDate:DateTime(2020),lastDate:DateTime(2050));if(d!=null&&mounted){setState(()=>date=d);load();}},child:Text(mode=='day'?DateFormat('dd/MM/yyyy').format(date):'${DateFormat('dd/MM').format(first)} – ${DateFormat('dd/MM').format(last)}',textAlign:TextAlign.center))),IconButton(visualDensity:VisualDensity.compact,tooltip:'Suivant',onPressed:()=>move(1),icon:const Icon(Icons.chevron_right)),TextButton(onPressed:(){setState(()=>date=DateUtils.dateOnly(DateTime.now()));load();},child:const Text('Aujourd’hui')),IconButton(visualDensity:VisualDensity.compact,tooltip:'Actualiser',onPressed:load,icon:const Icon(Icons.refresh,size:19))]),
      SizedBox(height:42,child:ListView(scrollDirection:Axis.horizontal,children:[for(final c in courts)Padding(padding:const EdgeInsets.only(right:6),child:FilterChip(label:Text('${c['name']}'),avatar:Icon(Icons.circle,size:10,color:courtColor(id(c['id']))),selected:!hidden.contains(id(c['id'])),visualDensity:VisualDensity.compact,materialTapTargetSize:MaterialTapTargetSize.shrinkWrap,onSelected:(v)=>setState(()=>v?hidden.remove(id(c['id'])):hidden.add(id(c['id'])))))])),
    ]else Wrap(spacing:4,runSpacing:2,crossAxisAlignment:WrapCrossAlignment.center,children:[
      for(final v in ['day','week','month'])ChoiceChip(label:Text({'day':'Jour','week':'Semaine','month':'Mois'}[v]!),selected:mode==v,visualDensity:VisualDensity.compact,materialTapTargetSize:MaterialTapTargetSize.shrinkWrap,onSelected:(_){setState(()=>mode=v);load();}),
      Row(mainAxisSize:MainAxisSize.min,children:[IconButton(visualDensity:VisualDensity.compact,tooltip:'Précédent',onPressed:()=>move(-1),icon:const Icon(Icons.chevron_left,size:20)),TextButton(onPressed:()async{final d=await showDatePicker(context:context,initialDate:date,firstDate:DateTime(2020),lastDate:DateTime(2050));if(d!=null&&mounted){setState(()=>date=d);load();}},style:TextButton.styleFrom(visualDensity:VisualDensity.compact,padding:const EdgeInsets.symmetric(horizontal:6)),child:Text(mode=='day'?DateFormat('dd/MM/yyyy').format(date):'${DateFormat('dd/MM/yyyy').format(first)} – ${DateFormat('dd/MM/yyyy').format(last)}')),IconButton(visualDensity:VisualDensity.compact,tooltip:'Suivant',onPressed:()=>move(1),icon:const Icon(Icons.chevron_right,size:20))]),
      TextButton(onPressed:(){setState(()=>date=DateUtils.dateOnly(DateTime.now()));load();},style:TextButton.styleFrom(visualDensity:VisualDensity.compact),child:const Text('Aujourd’hui')),IconButton(visualDensity:VisualDensity.compact,tooltip:'Actualiser',onPressed:load,icon:const Icon(Icons.refresh,size:19)),
      for(final c in courts)FilterChip(label:Text('${c['name']}'),avatar:Icon(Icons.circle,size:10,color:courtColor(id(c['id']))),selected:!hidden.contains(id(c['id'])),visualDensity:VisualDensity.compact,materialTapTargetSize:MaterialTapTargetSize.shrinkWrap,onSelected:(v)=>setState(()=>v?hidden.remove(id(c['id'])):hidden.add(id(c['id'])))),
    ]),
    if(widget.auth.can('reservations')) const Padding(padding: EdgeInsets.symmetric(vertical: 6),child: Text('Glissez une réservation vers un autre créneau ou terrain. En vue mois, déposez-la sur une autre date.')),
    if(loading||movingBooking)const LinearProgressIndicator(),if(error!=null)Text(error!),const SizedBox(height:4),
    if(error==null && !loading && mode=='day') _dailyTimeline(),
    if(error==null && !loading && mode!='day') LayoutBuilder(builder:(context,b){
      final cs=courts.where((c)=>!hidden.contains(id(c['id']))).toList();
      final cols=mode=='day'?cs.length:7;
      if(cols==0)return const Text('Sélectionnez un terrain.');
      final w=b.maxWidth<cols*145+65?cols*145.0+65:b.maxWidth;
      final dates=List.generate(days,(i)=>first.add(Duration(days:i)));
      final times={...slots.map((s)=>'${s['start']}'),...bookings.map(hour)}.toList()..sort();
      return SingleChildScrollView(scrollDirection:Axis.horizontal,child:SizedBox(width:w,child:Container(clipBehavior:Clip.antiAlias,decoration:BoxDecoration(color:theme.colorScheme.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:theme.dividerColor.withValues(alpha:.3))),child:Column(children:[
        if(mode=='month')... [Row(children:[for(final label in ['Lun','Mar','Mer','Jeu','Ven','Sam','Dim'])Expanded(child:Padding(padding:const EdgeInsets.all(12),child:Text(label,textAlign:TextAlign.center)))]),for(int r=0;r<6;r++)IntrinsicHeight(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(int i=0;i<7;i++)Expanded(child:ConstrainedBox(constraints:const BoxConstraints(minHeight:110),child:cell(dates[r*7+i],month:true)))]))]
        else ...[Row(children:[const SizedBox(width:65,child:Text('Heure',textAlign:TextAlign.center)),for(int i=0;i<cols;i++)Expanded(child:Padding(padding:const EdgeInsets.all(14),child:Text(mode=='day'?'${cs[i]['name']}':DateFormat('dd/MM').format(dates[i]),textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.bold))))]),
        for(final time in times)IntrinsicHeight(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[SizedBox(width:65,child:Center(child:Text(time,style:const TextStyle(fontSize:12)))),for(int i=0;i<cols;i++)Expanded(child:_timeCell(mode=='day'?date:dates[i],time,mode=='day'?id(cs[i]['id']):null))]))]
      ]))));
    }),
  ]);}); return widget.embedded ? content : AdminShell(auth:widget.auth,activeRoute:'/admin/reservations',title:'Réservations',child:content);}
  Widget _metric(String label,String value,IconData icon){final theme=Theme.of(context);final mobile=MediaQuery.sizeOf(context).width<600;return Container(padding:EdgeInsets.symmetric(horizontal:mobile?12:10,vertical:mobile?11:7),decoration:BoxDecoration(color:theme.colorScheme.surface,borderRadius:BorderRadius.circular(mobile?13:10),border:Border.all(color:theme.dividerColor.withValues(alpha:.25))),child:Row(children:[Icon(icon,size:mobile?20:19,color:theme.colorScheme.primary),const SizedBox(width:7),Expanded(child:Text(label,style:theme.textTheme.bodySmall,maxLines:2,overflow:TextOverflow.ellipsis)),const SizedBox(width:4),Text(value,style:theme.textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold))]));}
  Widget _dailyTimeline(){
    final theme=Theme.of(context);
    final cs=courts.where((c)=>!hidden.contains(id(c['id']))).toList();
    if(cs.isEmpty)return const Text('Sélectionnez un terrain.');
    final lists=cs.map((c){
      final cid=id(c['id']);
      final items=<Map<String,dynamic>>[];
      for(final s in slots.where((s)=>s['day']==day(date)&&id(s['court_id'])==cid)){
        if(!matches(date,cid).any((b)=>hour(b)==s['start']))items.add({'time':'${s['start']}','slot':s});
      }
      for(final b in matches(date,cid)){items.add({'time':hour(b),'booking':b});}
      items.sort((a,b)=>('${a['time']}').compareTo('${b['time']}'));
      return items;
    }).toList();
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(MediaQuery.sizeOf(context).width<600)
        Card(margin:EdgeInsets.zero,child:ExpansionTile(title:const Text('Statuts et types de match'),leading:const Icon(Icons.info_outline),initiallyExpanded:showMobileLegend,onExpansionChanged:(value)=>setState(()=>showMobileLegend=value),children:[Padding(padding:const EdgeInsets.fromLTRB(16,0,16,14),child:Wrap(spacing:12,runSpacing:8,children:[_legend(Icons.add_circle_outline,'Disponible',theme.colorScheme.primary),_legend(Icons.check_circle_outline,'Réglé',const Color(0xff22a06b)),_legend(Icons.schedule,'À régler',const Color(0xffd69b32)),_legend(Icons.block,'Indisponible',theme.colorScheme.onSurfaceVariant),Text('90 min / match',style:theme.textTheme.bodySmall),for(final e in reservationColors.entries)_legend(Icons.circle,reservationLabels[e.key]!,e.value)]))]))
      else Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Wrap(spacing:12,runSpacing:4,children:[_legend(Icons.add_circle_outline,'Disponible',theme.colorScheme.primary),_legend(Icons.check_circle_outline,'Réglé',const Color(0xff22a06b)),_legend(Icons.schedule,'À régler',const Color(0xffd69b32)),_legend(Icons.block,'Indisponible',theme.colorScheme.onSurfaceVariant),Text('90 min / match',style:theme.textTheme.bodySmall),for(final e in reservationColors.entries)_legend(Icons.circle,reservationLabels[e.key]!,e.value)])),
      SizedBox(height:MediaQuery.sizeOf(context).width<600?8:4),
      LayoutBuilder(builder:(context,b){
        if(MediaQuery.sizeOf(context).width<600)return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(int i=0;i<cs.length;i++)Padding(padding:const EdgeInsets.only(bottom:10),child:_courtScheduleCard(cs[i],lists[i],theme,context))]);
        final width=b.maxWidth<cs.length*210?cs.length*210.0:b.maxWidth;final col=width/cs.length;
        return SingleChildScrollView(scrollDirection:Axis.horizontal,child:SizedBox(width:width,child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(int i=0;i<cs.length;i++)SizedBox(width:col,child:Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:theme.colorScheme.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:theme.dividerColor.withValues(alpha:.35))),child:Column(children:[
            Row(children:[Icon(Icons.circle,size:10,color:courtColor(id(cs[i]['id']))),const SizedBox(width:8),Expanded(child:Text('${cs[i]['name']}',style:const TextStyle(fontWeight:FontWeight.w700))),Text('${lists[i].length}',style:theme.textTheme.bodySmall)]),const SizedBox(height:6),
            if(lists[i].isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('Aucun créneau')),
            for(final item in lists[i])Padding(padding:const EdgeInsets.only(bottom:4),child:SizedBox(width:double.infinity,child:ConstrainedBox(constraints:BoxConstraints(minHeight:MediaQuery.textScalerOf(context).scale(55)),child:item.containsKey('booking')?_bookingTile(item['booking']):_slotTile(item['slot'])))),
          ]))))
        ])));
      }),
    ]);
  }
  Widget _courtScheduleCard(dynamic court,List<Map<String,dynamic>> items,ThemeData theme,BuildContext context)=>Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:theme.colorScheme.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:theme.dividerColor.withValues(alpha:.35))),child:Column(children:[Row(children:[Icon(Icons.circle,size:10,color:courtColor(id(court['id']))),const SizedBox(width:8),Expanded(child:Text('${court['name']}',style:theme.textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w700))),Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:4),decoration:BoxDecoration(color:theme.colorScheme.primary.withValues(alpha:.12),borderRadius:BorderRadius.circular(20)),child:Text('${items.length}',style:theme.textTheme.labelMedium?.copyWith(fontWeight:FontWeight.w700)))]),const SizedBox(height:8),if(items.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('Aucun créneau')),for(final item in items)Padding(padding:const EdgeInsets.only(bottom:6),child:SizedBox(width:double.infinity,child:ConstrainedBox(constraints:BoxConstraints(minHeight:MediaQuery.textScalerOf(context).scale(55)),child:item.containsKey('booking')?_bookingTile(item['booking']):_slotTile(item['slot']))))]));
  Widget _legend(IconData icon,String title,Color color)=>Row(mainAxisSize:MainAxisSize.min,children:[Icon(icon,size:15,color:color),const SizedBox(width:5),Text(title,style:const TextStyle(fontSize:12))]);
  Future<void> editSlot(dynamic s) async {
    if(editingSchedule)return;
    setState(()=>editingSchedule=true);
    try {final changed=await editCalendarSlot(context,token:widget.auth.token,courtId:id(s['court_id']),start:'${s['start']}',courtName:'Terrain ${s['court_id']}');if(changed&&mounted)await load();}
    finally{if(mounted)setState(()=>editingSchedule=false);}
  }
  Widget _slotTile(dynamic s) => dropSlot(s, _slotContent(s));
  Widget _slotContent(dynamic s){final theme=Theme.of(context);final enabled=s['bookable']==true;final dark=theme.brightness==Brightness.dark;final color=enabled?(dark?const Color(0xff9cc6ff):const Color(0xff2863ba)):theme.colorScheme.onSurfaceVariant;return Material(color:enabled?(dark?const Color(0xff122640):const Color(0xfff3f7fd)):(dark?const Color(0xff101d30):const Color(0xfff5f5f7)),borderRadius:BorderRadius.circular(9),child:InkWell(borderRadius:BorderRadius.circular(9),onTap:enabled?()=>createFromSlot(date,s):null,child:Padding(padding:const EdgeInsets.symmetric(horizontal:8,vertical:3),child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:Text('${s['start']} – ${s['end']}',style:TextStyle(fontSize:11,color:color))),if(widget.auth.can('settings')) IconButton(tooltip:'Modifier le créneau',onPressed:editingSchedule||s['closure_reason']!=null?null:()=>editSlot(s),icon:Icon(Icons.edit_outlined,size:14,color:color),padding:EdgeInsets.zero,visualDensity:VisualDensity.compact,constraints:const BoxConstraints(minWidth:28,minHeight:24))]),const SizedBox(height:4),Row(children:[Icon(enabled?Icons.add_circle_outline:Icons.lock_outline,size:15,color:color),const SizedBox(width:5),Expanded(child:Text(enabled?'Disponible':s['closure_reason']!=null?'Fermé : ${s['closure_reason']}':'Indisponible',overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:12,fontWeight:FontWeight.w600,color:color)))])]))));}
  Widget _bookingTile(dynamic b) => draggableBooking(b, _bookingContent(b));
  Widget _bookingContent(dynamic b){
    final theme=Theme.of(context);
    final dark=theme.brightness==Brightness.dark;
    final c=(reservationColors[b['reservation_type']]??courtColor(id(b['court_id'])));
    final paid=id(b['paid_players']);
    final statusColor=paid>=payerCount(b)?(dark?const Color(0xff76e0a9):const Color(0xff187a49)):(dark?const Color(0xffffca72):const Color(0xff946000));
    return Material(
      color:Color.alphaBlend(c.withValues(alpha:dark ? .22 : .11),theme.colorScheme.surface),
      borderRadius:BorderRadius.circular(9),
      child:InkWell(
        borderRadius:BorderRadius.circular(9),onTap:()=>details(b),
        child:Container(
          decoration:BoxDecoration(border:Border(left:BorderSide(color:c,width:4))),
          padding:const EdgeInsets.symmetric(horizontal:7,vertical:5),
          child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[
            Wrap(spacing:8,runSpacing:2,crossAxisAlignment:WrapCrossAlignment.center,children:[
              Text('${hour(b)} – ${'${b['ends_at']}'.substring(11,16)}',style:TextStyle(fontSize:11,color:theme.colorScheme.onSurfaceVariant)),
              Text('$paid/${payerCount(b)} réglés${id(b['used_token'])==1?' · Jeton':''}',style:TextStyle(fontSize:11,color:statusColor,fontWeight:FontWeight.w600)),
            ]),
            const SizedBox(height:3),
            Text('${reservationLabel(b)} · ${reservationName(b)}',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13)),
          ]),
        ),
      ),
    );
  }
  Widget _timeCell(DateTime d,String time,int? court){
    final theme=Theme.of(context);
    final available=slots.where((s)=>s['day']==day(d)&&s['start']==time&&(court==null||id(s['court_id'])==court)&&!hidden.contains(id(s['court_id']))).toList();
    final events=matches(d,court).where((b)=>hour(b)==time).toList();
    return Container(constraints:const BoxConstraints(minHeight:48),padding:const EdgeInsets.all(4),decoration:BoxDecoration(border:Border.all(color:theme.dividerColor.withValues(alpha:.22))),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[...events.map(event),for(final s in available.where((s)=>s['closure_reason']==null)) dropSlot(s, Material(color:courtColor(id(s['court_id'])).withValues(alpha:.055),borderRadius:BorderRadius.circular(6),child:InkWell(onTap:s['bookable']==true?()=>createFromSlot(d,s):null,child:Padding(padding:const EdgeInsets.all(7),child:Text('T${s['court_id']} · ${s['bookable']==true?'Libre':'Indisponible'}',style:TextStyle(fontSize:11,color:courtColor(id(s['court_id'])))))))),for(final s in available.where((s)=>s['closure_reason']!=null)) Text('T${s['court_id']} · Fermé',style:const TextStyle(fontSize:11)),if(events.isEmpty&&available.every((s)=>s['bookable']!=true))const Padding(padding:EdgeInsets.all(6),child:Text('—',style:TextStyle(fontSize:11))) ]));
  }
}
