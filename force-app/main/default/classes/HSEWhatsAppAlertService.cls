/**
 * High/Critical HSE incident -> WhatsApp alert to opted-in contacts on the linked Account.
 * Audit/dedupe row is created before any callout; phone numbers are never stored in the audit body.
 * Template powershot_hse_alert (fr) is tried first; until Meta approves it, a detailed text
 * fallback is sent (delivers inside the 24h customer-service window / to verified test recipients).
 */
public with sharing class HSEWhatsAppAlertService implements Queueable, Database.AllowsCallouts {
    public static final String TEMPLATE_NAME='powershot_hse_alert';
    public static final String TEMPLATE_LANGUAGE='fr';
    private static final Integer MAX_PER_JOB=90;
    private List<Id> incidentIds;
    public HSEWhatsAppAlertService(List<Id> ids){ incidentIds=ids; }
    public static Boolean isAlertable(HSE_Incident__c i){
        return i!=null && i.Account__c!=null && (i.Severity__c=='High'||i.Severity__c=='Critical');
    }
    public static void enqueue(List<HSE_Incident__c> incidents){
        List<Id> ids=new List<Id>();
        for(HSE_Incident__c i:incidents) if(isAlertable(i)) ids.add(i.Id);
        if(!ids.isEmpty() && !System.isQueueable() && !System.isFuture()) System.enqueueJob(new HSEWhatsAppAlertService(ids));
    }
    /** Eligible recipient count, no DML/callout. */
    public static Integer dryRun(Id incidentId){
        HSE_Incident__c i=[SELECT Id,Account__c,Severity__c FROM HSE_Incident__c WHERE Id=:incidentId LIMIT 1];
        if(!isAlertable(i)) return 0;
        return [SELECT COUNT() FROM Contact WHERE AccountId=:i.Account__c AND WhatsApp_Opt_In__c=true AND MobilePhone!=null];
    }
    public void execute(QueueableContext ctx){
        Map<Id,HSE_Incident__c> incidents=new Map<Id,HSE_Incident__c>([
            SELECT Id,Name,Account__c,Severity__c,Incident_Type__c,Location__c,Incident_Date__c,Status__c
            FROM HSE_Incident__c WHERE Id IN :incidentIds]);
        Set<Id> accountIds=new Set<Id>();
        for(HSE_Incident__c i:incidents.values()) if(isAlertable(i)) accountIds.add(i.Account__c);
        Map<Id,List<Contact>> byAccount=new Map<Id,List<Contact>>();
        for(Contact c:[SELECT Id,AccountId,MobilePhone,WhatsApp_Opt_In__c FROM Contact
                       WHERE AccountId IN :accountIds AND WhatsApp_Opt_In__c=true AND MobilePhone!=null]){
            if(!byAccount.containsKey(c.AccountId)) byAccount.put(c.AccountId,new List<Contact>());
            byAccount.get(c.AccountId).add(c);
        }
        Integer sent=0;
        for(HSE_Incident__c inc:incidents.values()){
            if(!isAlertable(inc) || !byAccount.containsKey(inc.Account__c)) continue;
            for(Contact c:byAccount.get(inc.Account__c)){
                if(sent>=MAX_PER_JOB) break;
                // Revalidate consent/severity at send time (opt-out wins).
                Contact fresh=[SELECT Id,MobilePhone,WhatsApp_Opt_In__c FROM Contact WHERE Id=:c.Id LIMIT 1];
                String detail=detailText(inc);
                String dedupe=inc.Id+':'+c.Id+':'+TEMPLATE_NAME;
                if([SELECT COUNT() FROM WhatsApp_Message__c WHERE Dedupe_Key__c=:dedupe]>0) continue;
                WhatsApp_Message__c audit=new WhatsApp_Message__c(
                    Account__c=inc.Account__c,Contact__c=c.Id,HSE_Incident__c=inc.Id,
                    Direction__c='Outbound',Message_Type__c='Template',Template_Name__c=TEMPLATE_NAME,
                    Dedupe_Key__c=dedupe,Status__c='Failed',Message_Body__c='[QUEUED] '+detail,Timestamp__c=System.now());
                insert audit;
                if(fresh.WhatsApp_Opt_In__c!=true || String.isBlank(fresh.MobilePhone)){
                    audit.Message_Body__c='[SKIPPED_NO_OPT_IN_OR_NOT_ALERTABLE] '+detail; update audit; continue;
                }
                List<String> params=new List<String>{inc.Severity__c,inc.Incident_Type__c,inc.Location__c,inc.Name,
                    inc.Incident_Date__c==null?'':inc.Incident_Date__c.format(),inc.Status__c};
                WhatsAppOutboundService.SendResult r=WhatsAppOutboundService.sendTemplate(fresh.MobilePhone,TEMPLATE_NAME,TEMPLATE_LANGUAGE,params);
                if(r.isSuccess()){
                    audit.Status__c='Sent'; audit.WhatsApp_Message_ID__c=r.messageId;
                    audit.Message_Body__c='[SENT http='+r.statusCode+'] '+detail;
                }else{
                    WhatsAppOutboundService.SendResult t=WhatsAppOutboundService.sendText(fresh.MobilePhone,detail);
                    audit.Message_Type__c='Text';
                    audit.Status__c=t.isSuccess()?'Sent':'Failed';
                    audit.WhatsApp_Message_ID__c=t.messageId;
                    audit.Message_Body__c='[SENT_TEXT_FALLBACK template_pending http='+r.statusCode+' text_http='+t.statusCode+'] '+detail;
                }
                update audit; sent++;
            }
        }
    }
    public static String detailText(HSE_Incident__c inc){
        return 'Alerte HSE PowerShot — Sévérité : '+inc.Severity__c+', Type : '+inc.Incident_Type__c+
            ', Lieu : '+inc.Location__c+', Incident : '+inc.Name+', Date : '+
            (inc.Incident_Date__c==null?'':inc.Incident_Date__c.format())+', Statut : '+inc.Status__c;
    }
}
