/**
 * Apex proxy controller for SF-RAG.
 * Executes SOQL queries and DML operations on behalf of the current user.
 * All operations respect the user's permissions (with sharing).
 * Called from the LWC via postMessage bridge — Vercel never touches SF data directly.
 */
public with sharing class SfRagProxyController {
    /**
     * Execute a SOQL query. Returns JSON string of results.
     */
    @AuraEnabled
    public static QueryResult executeQuery(String soql) {
        try {
            List<sObject> records = Database.query(soql);
            QueryResult result = new QueryResult();
            result.totalSize = records.size();
            result.records = new List<Map<String, Object>>();

            for (sObject record : records) {
                result.records.add(flattenSObject(record));
            }
            return result;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * Get all queryable objects accessible to the current user.
     */
    @AuraEnabled(cacheable=true)
    public static List<ObjectInfo> describeGlobal() {
        List<ObjectInfo> objects = new List<ObjectInfo>();
        Map<String, Schema.SObjectType> globalDescribe = Schema.getGlobalDescribe();

        for (String objName : globalDescribe.keySet()) {
            Schema.DescribeSObjectResult objDesc = globalDescribe.get(objName)
                .getDescribe();
            if (objDesc.isAccessible() && objDesc.isQueryable()) {
                ObjectInfo info = new ObjectInfo();
                info.apiName = objDesc.getName();
                info.label = objDesc.getLabel();
                info.labelPlural = objDesc.getLabelPlural();
                info.isCustom = objDesc.isCustom();
                objects.add(info);
            }
        }
        return objects;
    }

    /**
     * Describe a specific object — returns fields, types, relationships.
     */
    @AuraEnabled(cacheable=true)
    public static ObjectDetail describeObject(String objectName) {
        try {
            Schema.SObjectType sObjectType = Schema.getGlobalDescribe()
                .get(objectName);
            if (sObjectType == null) {
                throw new AuraHandledException(
                    'Object not found: ' + objectName
                );
            }

            Schema.DescribeSObjectResult sObjDesc = sObjectType.getDescribe();
            ObjectDetail detail = new ObjectDetail();
            detail.apiName = sObjDesc.getName();
            detail.label = sObjDesc.getLabel();
            detail.labelPlural = sObjDesc.getLabelPlural();
            detail.isCustom = sObjDesc.isCustom();
            detail.fields = new List<FieldInfo>();
            detail.childRelationships = new List<ChildRelInfo>();

            for (
                Schema.SObjectField field : sObjDesc.fields.getMap().values()
            ) {
                Schema.DescribeFieldResult fieldDesc = field.getDescribe();
                if (!fieldDesc.isAccessible())
                    continue;

                FieldInfo fi = new FieldInfo();
                fi.apiName = fieldDesc.getName();
                fi.label = fieldDesc.getLabel();
                fi.fieldType = String.valueOf(fieldDesc.getType())
                    .toLowerCase();
                fi.isFilterable = fieldDesc.isFilterable();
                fi.isSortable = fieldDesc.isSortable();
                fi.isGroupable = fieldDesc.isGroupable();
                fi.isCreateable = fieldDesc.isCreateable();
                fi.isUpdateable = fieldDesc.isUpdateable();
                fi.isNillable = fieldDesc.isNillable();
                fi.length = fieldDesc.getLength();

                if (
                    fieldDesc.getReferenceTo() != null &&
                    !fieldDesc.getReferenceTo().isEmpty()
                ) {
                    fi.referenceTo = new List<String>();
                    for (Schema.SObjectType ref : fieldDesc.getReferenceTo()) {
                        fi.referenceTo.add(ref.getDescribe().getName());
                    }
                    fi.relationshipName = fieldDesc.getRelationshipName();
                }

                if (
                    fieldDesc.getType() == Schema.DisplayType.PICKLIST ||
                    fieldDesc.getType() == Schema.DisplayType.MULTIPICKLIST
                ) {
                    fi.picklistValues = new List<String>();
                    for (
                        Schema.PicklistEntry pe : fieldDesc.getPicklistValues()
                    ) {
                        if (pe.isActive())
                            fi.picklistValues.add(pe.getValue());
                    }
                }

                detail.fields.add(fi);
            }

            for (
                Schema.ChildRelationship cr : sObjDesc.getChildRelationships()
            ) {
                if (cr.getRelationshipName() == null)
                    continue;
                ChildRelInfo cri = new ChildRelInfo();
                cri.childObject = cr.getChildSObject().getDescribe().getName();
                cri.relationshipName = cr.getRelationshipName();
                cri.fieldName = cr.getField().getDescribe().getName();
                detail.childRelationships.add(cri);
            }

            return detail;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * Create records in Salesforce.
     */
    @AuraEnabled
    public static List<DmlResult> createRecords(
        String objectType,
        String recordsJson
    ) {
        try {
            Schema.SObjectType sObjectType = Schema.getGlobalDescribe()
                .get(objectType);
            if (sObjectType == null) {
                throw new AuraHandledException(
                    'Object not found: ' + objectType
                );
            }

            List<Map<String, Object>> recordMaps = (List<Map<String, Object>>) JSON.deserializeUntyped(
                recordsJson
            );
            List<sObject> records = new List<sObject>();

            for (Map<String, Object> recordMap : recordMaps) {
                sObject record = sObjectType.newSObject();
                for (String fieldName : recordMap.keySet()) {
                    record.put(fieldName, recordMap.get(fieldName));
                }
                records.add(record);
            }

            Database.SaveResult[] saveResults = Database.insert(records, false);
            List<DmlResult> results = new List<DmlResult>();

            for (Database.SaveResult sr : saveResults) {
                DmlResult dr = new DmlResult();
                dr.success = sr.isSuccess();
                dr.recordId = sr.isSuccess() ? sr.getId() : null;
                if (!sr.isSuccess()) {
                    dr.errors = new List<String>();
                    for (Database.Error err : sr.getErrors()) {
                        dr.errors.add(err.getMessage());
                    }
                }
                results.add(dr);
            }
            return results;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    // ── Helper: flatten sObject to Map ──
    private static Map<String, Object> flattenSObject(sObject record) {
        Map<String, Object> result = new Map<String, Object>();
        Map<String, Object> populated = record.getPopulatedFieldsAsMap();

        for (String key : populated.keySet()) {
            Object value = populated.get(key);
            if (value instanceof sObject) {
                // Flatten related record
                Map<String, Object> nested = flattenSObject((sObject) value);
                for (String nestedKey : nested.keySet()) {
                    result.put(key + '.' + nestedKey, nested.get(nestedKey));
                }
            } else if (value instanceof List<sObject>) {
                // Skip child relationship lists for now
            } else {
                result.put(key, value);
            }
        }
        return result;
    }

    // ── Response Types ──
    public class QueryResult {
        @AuraEnabled
        public Integer totalSize;
        @AuraEnabled
        public List<Map<String, Object>> records;
    }

    public class ObjectInfo {
        @AuraEnabled
        public String apiName;
        @AuraEnabled
        public String label;
        @AuraEnabled
        public String labelPlural;
        @AuraEnabled
        public Boolean isCustom;
    }

    public class ObjectDetail {
        @AuraEnabled
        public String apiName;
        @AuraEnabled
        public String label;
        @AuraEnabled
        public String labelPlural;
        @AuraEnabled
        public Boolean isCustom;
        @AuraEnabled
        public List<FieldInfo> fields;
        @AuraEnabled
        public List<ChildRelInfo> childRelationships;
    }

    public class FieldInfo {
        @AuraEnabled
        public String apiName;
        @AuraEnabled
        public String label;
        @AuraEnabled
        public String fieldType;
        @AuraEnabled
        public Boolean isFilterable;
        @AuraEnabled
        public Boolean isSortable;
        @AuraEnabled
        public Boolean isGroupable;
        @AuraEnabled
        public Boolean isCreateable;
        @AuraEnabled
        public Boolean isUpdateable;
        @AuraEnabled
        public Boolean isNillable;
        @AuraEnabled
        public Integer length;
        @AuraEnabled
        public List<String> referenceTo;
        @AuraEnabled
        public String relationshipName;
        @AuraEnabled
        public List<String> picklistValues;
    }

    public class ChildRelInfo {
        @AuraEnabled
        public String childObject;
        @AuraEnabled
        public String relationshipName;
        @AuraEnabled
        public String fieldName;
    }

    public class DmlResult {
        @AuraEnabled
        public Boolean success;
        @AuraEnabled
        public String recordId;
        @AuraEnabled
        public List<String> errors;
    }
}