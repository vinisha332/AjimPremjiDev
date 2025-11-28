public class APFS_WhatsAppHelper {
    public class WAMessage {
        @AuraEnabled public String mobile;
        @AuraEnabled public String messageType;
        @AuraEnabled public Map<String, String> varMap;
        @AuraEnabled public String languageCode;

        public WAMessage(String mobile, String messageType, Map<String, String> varMap, String languageCode) {
            this.mobile = mobile;
            this.messageType = messageType;
            this.varMap = varMap;
            this.languageCode = languageCode;
        }
    }
}