public with sharing class SfMetaCatalogService {
    public class ObjInfo {
        public String apiName;
        public List<String> fields = new List<String>();
        public List<String> parents = new List<String>();     // relationship field -> parent sObject
        public List<String> children = new List<String>();    // child relationship name -> child sObject
    }
    public class Catalog {
        public List<ObjInfo> objects = new List<ObjInfo>();
    }

    // Limits to keep the system message small. Tune as needed.
    static final Integer MAX_OBJECTS = 120;      // prioritize standard + popular custom
    static final Integer MAX_FIELDS  = 40;       // per object
    static final Integer MAX_CHILDREN = 30;      // per object

    public static Catalog buildCatalog() {
        Catalog cat = new Catalog();
        // Prioritize standard + common CRM objects first
        Set<String> priority = new Set<String>{
            'Account','Contact','Lead','Opportunity','Case','Task','Event','Product2',
            'Pricebook2','PricebookEntry','Order','OrderItem','Contract','Asset',
            'Campaign','CampaignMember','Entitlement','ServiceContract','WorkOrder','WorkOrderLineItem',
            'User','Group','QueueSobject'
        };

        Map<String, Schema.SObjectType> types = Schema.getGlobalDescribe();
        // Sort: priority first, then alpha
        List<String> names = new List<String>(types.keySet());
        names.sort();
        List<String> ordered = new List<String>();
        for (String n : priority) if (types.containsKey(n)) ordered.add(n);
        for (String n : names) if (!priority.contains(n)) ordered.add(n);

        Integer count = 0;
        for (String name : ordered) {
            if (count++ >= MAX_OBJECTS) break;
            Schema.DescribeSObjectResult d = types.get(name).getDescribe();
            if (!d.isCreateable() && !d.isAccessible()) continue;

            ObjInfo o = new ObjInfo();
            o.apiName = name;

            // Fields
            Integer fCount = 0;
            for (Schema.SObjectField f : d.fields.getMap().values()) {
                if (fCount >= MAX_FIELDS) break;
                Schema.DescribeFieldResult fd = f.getDescribe();
                o.fields.add(fd.getName());
                if (fd.getRelationshipName() != null && fd.getReferenceTo() != null && !fd.getReferenceTo().isEmpty()) {
                    // parent
                    o.parents.add(fd.getName() + ' -> ' + fd.getReferenceTo()[0].getDescribe().getName());
                }
                fCount++;
            }

            // Children
            Integer cCount = 0;
            for (Schema.ChildRelationship cr : d.getChildRelationships()) {
                if (cCount >= MAX_CHILDREN) break;
                if (cr.getChildSObject() != null && cr.getRelationshipName() != null) {
                    o.children.add(cr.getRelationshipName() + ' -> ' + cr.getChildSObject());
                    cCount++;
                }
            }
            cat.objects.add(o);
        }
        return cat;
    }
}
