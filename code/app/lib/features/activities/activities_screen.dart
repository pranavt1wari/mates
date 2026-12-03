import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api/api_exception.dart';
import '../auth/auth_controller.dart';

class ActivitiesScreen extends ConsumerStatefulWidget {
 const ActivitiesScreen({super.key,required this.id,required this.room});
 final String id;final bool room;
 @override ConsumerState<ActivitiesScreen> createState()=>_ActivitiesState();
}
class _ActivitiesState extends ConsumerState<ActivitiesScreen> {
 List<Map<String,dynamic>>? _items;String? _error;bool _busy=false;
 String get _path=>widget.room?'/communities/${widget.id}/events':'/matches/${widget.id}/recommendations';
 @override void initState(){super.initState();_load();}
 Future<void> _load()async{try{final data=await ref.read(authRepositoryProvider).client.get(_path);if(mounted)setState((){_items=(data['items'] as List).cast<Map<String,dynamic>>();_error=null;});}on ApiException catch(e){if(mounted)setState(()=>_error=e.message);}}
 Future<void> _act(Future<void> Function() action)async{if(_busy)return;setState(()=>_busy=true);try{await action();await _load();}on ApiException catch(e){if(mounted)setState(()=>_error=e.message);}finally{if(mounted)setState(()=>_busy=false);}}
 Future<void> _add()async{
  final title=TextEditingController(),note=TextEditingController();String domain='music';DateTime? starts;
  final save=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
   title:Text(widget.room?'Host a discussion':'Recommend something'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextField(controller:title,maxLength:160,decoration:InputDecoration(labelText:widget.room?'Event title':'Title or artist')),
    if(!widget.room)DropdownButton<String>(value:domain,isExpanded:true,items:const [DropdownMenuItem(value:'music',child:Text('Listen')),DropdownMenuItem(value:'movie',child:Text('Watch')),DropdownMenuItem(value:'book',child:Text('Read'))],onChanged:(v)=>update(()=>domain=v!)),
    TextField(controller:note,maxLength:600,maxLines:3,decoration:InputDecoration(labelText:widget.room?'What will you discuss?':'Why do you recommend it?')),
    if(widget.room)TextButton.icon(icon:const Icon(Icons.schedule),label:Text(starts==null?'Choose local date and time':starts.toString()),onPressed:()async{
     final day=await showDatePicker(context:ctx,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:365)),initialDate:DateTime.now());if(day==null||!ctx.mounted)return;
     final time=await showTimePicker(context:ctx,initialTime:TimeOfDay.now());if(time!=null&&ctx.mounted)update(()=>starts=DateTime(day.year,day.month,day.day,time.hour,time.minute));
    }),
   ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Create'))],)));
  final titleValue=title.text.trim(),noteValue=note.text.trim();title.dispose();note.dispose();
  if(save!=true||!mounted)return;
  if(titleValue.isEmpty||(widget.room&&(starts==null||!starts!.isAfter(DateTime.now())))){setState(()=>_error='Enter a title${widget.room?' and choose a future time':''}.');return;}
  await _act(()async{await ref.read(authRepositoryProvider).client.post(_path,body:widget.room?{'title':titleValue,'description':noteValue,'startsAt':starts!.toUtc().toIso8601String()}:{'domain':domain,'title':titleValue,'note':noteValue});});
 }
 Future<void> _reflect(Map<String,dynamic> item)async{
  final input=TextEditingController(text:item['reflection'] as String? ?? '');bool tried=item['tried']==true;
  final save=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title:const Text('How was it?'),content:Column(mainAxisSize:MainAxisSize.min,children:[CheckboxListTile(value:tried,onChanged:(v)=>update(()=>tried=v!),title:const Text('I tried this recommendation')),TextField(controller:input,maxLength:1000,maxLines:4,decoration:const InputDecoration(labelText:'Your reflection'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save'))])));
  final reflection=input.text;input.dispose();if(save!=true||!mounted)return;
  await _act(()async{await ref.read(authRepositoryProvider).client.patch('/recommendations/${item['id']}',body:{'tried':tried,'reflection':reflection});});
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.room?'Room events':'Our recommendation queue')),floatingActionButton:FloatingActionButton.extended(onPressed:_busy?null:_add,icon:const Icon(Icons.add),label:Text(widget.room?'Host a discussion':'Recommend')),body:RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.fromLTRB(16,16,16,100),children:[
  Text(widget.room?'Choose something to discuss, set a time, and meet here in the room chat.':'Trade one recommendation each. Try it, then come back and share what you thought.',style:Theme.of(context).textTheme.bodyLarge),const SizedBox(height:16),
  if(_error!=null)ListTile(title:Text(_error!),trailing:IconButton(onPressed:_load,icon:const Icon(Icons.refresh))),
  if(_items==null&&_error==null)const Center(child:CircularProgressIndicator()),
  if(_items?.isEmpty??false)const Padding(padding:EdgeInsets.all(24),child:Text('Nothing here yet. Create the first one.')),
  for(final item in _items??<Map<String,dynamic>>[])Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text(item['title'] as String,style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:8),
   Text((widget.room?item['description']:item['note']) as String? ?? ''),
   if(widget.room)...[Text('Hosted by ${item['host']??'a room member'}'),Text('${DateTime.parse(item['startsAt'] as String).toLocal()} • ${item['attendees']} attending'),TextButton(onPressed:_busy?null:()=>_act(()async{await ref.read(authRepositoryProvider).client.post('/events/${item['id']}/rsvp',body:{'attending':item['attending']!=true});}),child:Text(item['attending']==true?'Cancel RSVP':'Join event'))]
   else ...[Text('Recommended by ${item['addedBy']??'your connection'} • ${item['domain']}'),for(final response in (item['responses'] as List? ?? []))Padding(padding:const EdgeInsets.only(top:8),child:Text('${response['name']??'Your connection'}${response['tried']==true?' tried it':''}: ${response['reflection']}')),TextButton(onPressed:_busy?null:()=>_reflect(item),child:const Text('Mark tried / share a reflection'))],
   if(item['mine']==true)TextButton(onPressed:_busy?null:()async{final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(widget.room?'Cancel this event?':'Remove this recommendation?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Keep')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Remove'))]));if(yes==true&&mounted)await _act(()async{await ref.read(authRepositoryProvider).client.delete('/${widget.room?'events':'recommendations'}/${item['id']}');});},child:Text(widget.room?'Cancel event':'Remove')),
  ]))),
 ])));
}
