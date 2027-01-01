trigger HSEWhatsAppAlertTrigger on HSE_Incident__c (after insert, after update) {
    List<HSE_Incident__c> toAlert=new List<HSE_Incident__c>();
    for(HSE_Incident__c inc:Trigger.new){
        if(!HSEWhatsAppAlertService.isAlertable(inc)) continue;
        if(Trigger.isInsert){ toAlert.add(inc); continue; }
        HSE_Incident__c old=Trigger.oldMap.get(inc.Id);
        Boolean wasAlertable=HSEWhatsAppAlertService.isAlertable(old);
        if(!wasAlertable || old.Account__c!=inc.Account__c) toAlert.add(inc);
    }
    if(!toAlert.isEmpty()) HSEWhatsAppAlertService.enqueue(toAlert);
}
