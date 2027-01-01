/**
 * Sends WhatsApp Cloud API messages via Named Credential WhatsApp_API.
 * Secrets stay in External Credential / WhatsApp_Config__c; never log tokens or phone numbers.
 */
public with sharing class WhatsAppOutboundService {
    public class WhatsAppException extends Exception {}
    public class SendResult {
        public Integer statusCode; public String messageId; public String body;
        public SendResult(Integer s, String m, String b){statusCode=s;messageId=m;body=b;}
        public Boolean isSuccess(){ return statusCode>=200 && statusCode<300; }
    }
    private static String phoneNumberId(){
        WhatsApp_Config__c cfg = WhatsApp_Config__c.getInstance();
        if(cfg==null || String.isBlank(cfg.Phone_Number_ID__c)) throw new WhatsAppException('WhatsApp Phone Number ID is not configured.');
        return cfg.Phone_Number_ID__c;
    }
    private static String normalize(String to){ return to==null?'':to.replaceAll('[^0-9]',''); }
    private static SendResult post(String path, Map<String,Object> payload){
        HttpRequest req=new HttpRequest();
        req.setEndpoint('callout:WhatsApp_API/'+path);
        req.setMethod('POST'); req.setHeader('Content-Type','application/json');
        req.setBody(JSON.serialize(payload)); req.setTimeout(30000);
        HttpResponse res=new Http().send(req);
        String mid;
        try{
            Map<String,Object> parsed=(Map<String,Object>)JSON.deserializeUntyped(res.getBody());
            List<Object> msgs=(List<Object>)parsed.get('messages');
            if(msgs!=null && !msgs.isEmpty()) mid=(String)((Map<String,Object>)msgs[0]).get('id');
        }catch(Exception ignored){}
        return new SendResult(res.getStatusCode(),mid,res.getBody());
    }
    public static SendResult sendText(String to,String body){
        return post(phoneNumberId()+'/messages',new Map<String,Object>{
            'messaging_product'=>'whatsapp','recipient_type'=>'individual','to'=>normalize(to),
            'type'=>'text','text'=>new Map<String,Object>{'preview_url'=>false,'body'=>body}});
    }
    public static SendResult sendTemplate(String to,String templateName,String languageCode){
        return sendTemplate(to,templateName,languageCode,null);
    }
    public static SendResult sendTemplate(String to,String templateName,String languageCode,List<String> bodyParams){
        Map<String,Object> template=new Map<String,Object>{'name'=>templateName,
            'language'=>new Map<String,Object>{'code'=>languageCode}};
        if(bodyParams!=null && !bodyParams.isEmpty()){
            List<Object> params=new List<Object>();
            for(String p:bodyParams) params.add(new Map<String,Object>{'type'=>'text','text'=>p});
            template.put('components',new List<Object>{new Map<String,Object>{'type'=>'body','parameters'=>params}});
        }
        return post(phoneNumberId()+'/messages',new Map<String,Object>{
            'messaging_product'=>'whatsapp','recipient_type'=>'individual','to'=>normalize(to),
            'type'=>'template','template'=>template});
    }
    /** Submit powershot_hse_alert (fr, UTILITY, 6 body params) once WABA_ID__c is set. */
    public static SendResult createHSETemplate(){
        WhatsApp_Config__c cfg=WhatsApp_Config__c.getInstance();
        if(cfg==null || String.isBlank(cfg.WABA_ID__c)) throw new WhatsAppException('Set WhatsApp_Config__c.WABA_ID__c first.');
        String body='Alerte HSE PowerShot — Sévérité : {{1}}, Type : {{2}}, Lieu : {{3}}, Incident : {{4}}, Date : {{5}}, Statut : {{6}}. Veuillez consulter PowerShot pour les détails.';
        return post(cfg.WABA_ID__c+'/message_templates',new Map<String,Object>{
            'name'=>'powershot_hse_alert','language'=>'fr','category'=>'UTILITY',
            'components'=>new List<Object>{new Map<String,Object>{'type'=>'BODY','text'=>body,
              'example'=>new Map<String,Object>{'body_text'=>new List<Object>{new List<Object>{'Critical','Injury','Site Démo','0077','01/01/2027','Open'}}}}}});
    }
}
