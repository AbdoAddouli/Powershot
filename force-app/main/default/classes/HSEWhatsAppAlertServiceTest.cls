@isTest
private class HSEWhatsAppAlertServiceTest {
    private class Mock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req){
            HttpResponse res=new HttpResponse(); res.setHeader('Content-Type','application/json');
            if(req.getBody()!=null && req.getBody().contains('powershot_hse_alert')){
                res.setStatusCode(404); res.setBody('{"error":{"message":"template not found"}}');
            }else{
                res.setStatusCode(200); res.setBody('{"messages":[{"id":"wamid.TEST"}]}');
            }
            return res;
        }
    }
    @isTest static void criticalAlertsOnlyOptedInAndDedupes(){
        Account a=new Account(Name='TEST WhatsApp'); insert a;
        Contact opted=new Contact(LastName='Opted',AccountId=a.Id,MobilePhone='+10000000000',WhatsApp_Opt_In__c=true,WhatsApp_Opt_In_At__c=System.now());
        Contact notOpted=new Contact(LastName='No',AccountId=a.Id,MobilePhone='+10000000001',WhatsApp_Opt_In__c=false);
        Contact noMobile=new Contact(LastName='NoMobile',AccountId=a.Id,WhatsApp_Opt_In__c=true);
        insert new List<Contact>{opted,notOpted,noMobile};
        WhatsApp_Config__c cfg=new WhatsApp_Config__c(SetupOwnerId=UserInfo.getOrganizationId(),Phone_Number_ID__c='1234567890');
        insert cfg;
        Test.setMock(HttpCalloutMock.class,new Mock());
        Test.startTest();
        HSE_Incident__c inc=new HSE_Incident__c(Account__c=a.Id,Severity__c='Critical',Incident_Type__c='Injury',
            Location__c='TEST Site',Status__c='Open',Incident_Date__c=Date.today());
        insert inc;
        Test.stopTest();
        List<WhatsApp_Message__c> audits=[SELECT Status__c,Template_Name__c,Message_Body__c,Contact__c FROM WhatsApp_Message__c WHERE HSE_Incident__c=:inc.Id];
        System.assertEquals(1,audits.size());
        System.assertEquals('Sent',audits[0].Status__c);
        System.assertEquals(opted.Id,audits[0].Contact__c);
        System.assert(!audits[0].Message_Body__c.contains('000000000'),'audit must not store phone');
        System.assertEquals(1,HSEWhatsAppAlertService.dryRun(inc.Id));
    }
    @isTest static void lowSeverityDoesNotAlert(){
        Account a=new Account(Name='TEST Low'); insert a;
        insert new Contact(LastName='Opted',AccountId=a.Id,MobilePhone='+10000000000',WhatsApp_Opt_In__c=true);
        Test.setMock(HttpCalloutMock.class,new Mock());
        Test.startTest();
        HSE_Incident__c inc=new HSE_Incident__c(Account__c=a.Id,Severity__c='Low',Incident_Type__c='Near Miss',Location__c='TEST',Status__c='Open');
        insert inc;
        Test.stopTest();
        System.assertEquals(0,[SELECT COUNT() FROM WhatsApp_Message__c WHERE HSE_Incident__c=:inc.Id]);
        System.assertEquals(0,HSEWhatsAppAlertService.dryRun(inc.Id));
    }
}
