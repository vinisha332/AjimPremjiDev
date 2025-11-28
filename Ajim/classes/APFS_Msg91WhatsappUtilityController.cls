/**
 * @description       : Utility class for sending WhatsApp messages via MSG91 API.
 *                      Supports both single and bulk WA operations using Queueable Apex.
 * @implements        : Queueable, Database.AllowsCallouts
 * 
 * @author            : girish.kumar@cloudodyssey.co
 * @last modified on  : 05-09-2025
 */
public without sharing class APFS_Msg91WhatsappUtilityController implements Queueable, Database.AllowsCallouts {

    private List<APFS_WhatsAppHelper.WAMessage> waMessages;

    // Constructor for single WA message
    public APFS_Msg91WhatsappUtilityController(String mobile, String messageType, Map<String, String> varMap, String languageCode) {
        this.waMessages = new List<APFS_WhatsAppHelper.WAMessage>();
        this.waMessages.add(new APFS_WhatsAppHelper.WAMessage(mobile, messageType, varMap, languageCode));
        System.debug('APFS_Msg91WhatsappUtilityController - Initialized for single WA message');
    }

    // Constructor for bulk WA messages
    public APFS_Msg91WhatsappUtilityController(List<APFS_WhatsAppHelper.WAMessage> waMessages) {
        this.waMessages = waMessages;
        System.debug('APFS_Msg91WhatsappUtilityController - Initialized for bulk WA messages');
    }

    /**
     * Executes the Queueable job for sending WA messages.
     */
    public void execute(QueueableContext context) {
        System.debug('APFS_Msg91WhatsappUtilityController.execute - Started execution');

        try {
            for (APFS_WhatsAppHelper.WAMessage wa : waMessages) {
                System.debug('Processing WA for mobile: ' + wa.mobile + ', message type: ' + wa.messageType);

                // Get template details from metadata
                WhatsApp_Template__mdt templateRec = getTemplateByMessageType(wa.messageType);

                // Ensure country code
                String mobile = wa.mobile.startsWith('91') ? wa.mobile : '91' + wa.mobile;

                // Send WA message
                sendWaRequest(mobile, wa, templateRec);
            }
        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_Msg91WhatsappUtilityController', 'execute', e.getMessage(), UserInfo.getUserId());
            System.debug('APFS_Msg91WhatsappUtilityController.execute - Exception: ' + e.getMessage());
        }

        System.debug('APFS_Msg91WhatsappUtilityController.execute - Finished execution');
    }

    /**
     * Retrieves the WhatsApp template record from metadata.
     */
    private static WhatsApp_Template__mdt getTemplateByMessageType(String messageType) {
        List<WhatsApp_Template__mdt> templates = [
            SELECT Template_Name__c, Namespace__c, Integrated_Phone_Number__c
            FROM WhatsApp_Template__mdt
            WHERE Template_Type__c = :messageType
            LIMIT 1
        ];
        if (templates.isEmpty()) {
            throw new APFS_CustomException('Template not found for message type: ' + messageType);
        }
        return templates[0];
    }

    /**
     * Sends WhatsApp message using MSG91 API.
     */
    private static void sendWaRequest(String mobile, APFS_WhatsAppHelper.WAMessage wa, WhatsApp_Template__mdt templateRec) {
        System.debug('APFS_Msg91WhatsappUtilityController.sendWaRequest - Sending WA message to: ' + mobile);

        String endpoint = 'callout:MSG91_WhatsApp/whatsapp/whatsapp-outbound-message/bulk/';

        // Build payload
        Map<String, Object> payload = new Map<String, Object>();
        payload.put('integrated_number', templateRec.Integrated_Phone_Number__c);
        payload.put('content_type', 'template');

        Map<String, Object> innerPayload = new Map<String, Object>();
        innerPayload.put('messaging_product', 'whatsapp');
        innerPayload.put('type', 'template');

        Map<String, Object> template = new Map<String, Object>();
        template.put('name', templateRec.Template_Name__c);
        template.put('language', new Map<String, Object>{ 'code' => wa.languageCode, 'policy' => 'deterministic' });
        template.put('namespace', templateRec.Namespace__c);

        // Add to_and_components
        Map<String, Object> toAndComponents = new Map<String, Object>();
        toAndComponents.put('to', new List<String>{ mobile });

        // Build components.body from varMap
        List<Object> bodyComponents = new List<Object>();
        for (String key : wa.varMap.keySet()) {
            bodyComponents.add(new Map<String, Object>{
                'type' => 'text',
                'text' => wa.varMap.get(key)
            });
        }
        toAndComponents.put('components', new Map<String, Object>{ 'body' => bodyComponents });

        template.put('to_and_components', new List<Object>{ toAndComponents });
        innerPayload.put('template', template);
        payload.put('payload', innerPayload);

        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setBody(JSON.serialize(payload));

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() != 200 && res.getStatusCode() != 202) {
                throw new APFS_CustomException('Failed WA message. Status: ' + res.getStatus() + ', Response: ' + res.getBody());
            }

            System.debug('APFS_Msg91WhatsappUtilityController.sendWaRequest - Success: ' + res.getBody());
        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_Msg91WhatsappUtilityController', 'sendWaRequest', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Failed to send WA message: ' + e.getMessage());
        }
    }

    /**
     * Public method to enqueue a single WA message.
     */
    public static void sendWhatsApp(String mobile, String messageType, Map<String, String> varMap, String languageCode) {
        System.enqueueJob(new APFS_Msg91WhatsappUtilityController(mobile, messageType, varMap, languageCode));
    }

    /**
     * Public method to enqueue bulk WA messages.
     */
    public static void sendBulkWhatsApp(List<APFS_WhatsAppHelper.WAMessage> waMessages) {
        System.enqueueJob(new APFS_Msg91WhatsappUtilityController(waMessages));
    }
}