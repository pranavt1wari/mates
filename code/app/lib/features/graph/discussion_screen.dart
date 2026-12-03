import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../auth/auth_controller.dart';
import '../../core/api/api_exception.dart';
class DiscussionScreen extends ConsumerStatefulWidget {
 const DiscussionScreen({super.key,required this.dropId,required this.title});
 final String dropId,title;
 @override ConsumerState<DiscussionScreen> createState()=>_DiscussionState();
}
class _DiscussionState extends ConsumerState<DiscussionScreen>{
 final _input=TextEditingController();List<Map<String,dynamic>>? _comments;final _revealed=<String>{};bool _spoiler=false,_sending=false;String? _error;
 @override void initState(){super.initState();_load();}
 @override void dispose(){_input.dispose();super.dispose();}
 Future<void> _load()async{try{final result=await ref.read(authRepositoryProvider).client.get('/drops/${widget.dropId}/comments');if(mounted)setState(()=>_comments=(result['comments'] as List).cast<Map<String,dynamic>>());}on ApiException catch(e){if(mounted)setState(()=>_error=e.message);}}
 Future<void> _send()async{final text=_input.text.trim();if(text.isEmpty||_sending)return;setState(()=>_sending=true);try{await ref.read(authRepositoryProvider).client.post('/drops/${widget.dropId}/comments',body:{'content':text,'spoiler':_spoiler});if(!mounted)return;_input.clear();setState(()=>_error=null);await _load();}on ApiException catch(e){if(mounted)setState(()=>_error=e.message);}finally{if(mounted)setState(()=>_sending=false);}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.title)),body:SafeArea(child:Column(children:[
  if(_error!=null)ListTile(title:Text(_error!),trailing:IconButton(onPressed:_load,icon:const Icon(Icons.refresh))),
  Expanded(child:_comments==null?const Center(child:CircularProgressIndicator()):RefreshIndicator(onRefresh:_load,child:ListView(children:[
   if(_comments!.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Text('What did this make you think or feel? Start the discussion.')),
   for(final comment in _comments!)ListTile(title:Text(comment['name'] as String? ?? 'Member'),subtitle:comment['spoiler']==true&&!_revealed.contains(comment['id'])?TextButton(onPressed:()=>setState(()=>_revealed.add(comment['id'] as String)),child:const Text('Contains spoilers · reveal')):SelectableText(comment['content'] as String),trailing:comment['mine']==true?IconButton(tooltip:'Delete your comment',icon:const Icon(Icons.delete_outline),onPressed:()async{try{await ref.read(authRepositoryProvider).client.delete('/comments/${comment['id']}');await _load();}on ApiException catch(e){if(mounted)setState(()=>_error=e.message);}}):null),
  ]))),
  Padding(padding:const EdgeInsets.all(12),child:Column(children:[TextField(controller:_input,minLines:1,maxLines:4,maxLength:2000,decoration:const InputDecoration(labelText:'Add to the discussion')),Row(children:[Checkbox(value:_spoiler,onChanged:(v)=>setState(()=>_spoiler=v!)),const Text('Contains spoilers'),const Spacer(),FilledButton(onPressed:_sending?null:_send,child:const Text('Post'))])])),
 ])));
}
