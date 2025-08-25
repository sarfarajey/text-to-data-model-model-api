@IsTest
private class SfMetaCatalogServiceTest {

    @IsTest
    static void buildCatalog_basicShape() {
        // Act
        SfMetaCatalogService.Catalog cat = SfMetaCatalogService.buildCatalog();

        // Assert: catalog exists and has objects
        System.assertNotEquals(null, cat, 'Catalog should not be null');
        System.assertNotEquals(null, cat.objects, 'Catalog.objects should not be null');
        System.assert(cat.objects.size() > 0, 'Catalog.objects should contain entries');

        // Assert: each entry has minimally required fields
        for (SfMetaCatalogService.ObjInfo o : cat.objects) {
            System.assertNotEquals(null, o.apiName, 'apiName should be set');
            System.assertNotEquals(null, o.fields, 'fields list should not be null');
            System.assertNotEquals(null, o.parents, 'parents list should not be null');
            System.assertNotEquals(null, o.children, 'children list should not be null');
        }
    }

    @IsTest
    static void buildCatalog_containsStandardObjectsWhenAccessible() {
        // Act
        SfMetaCatalogService.Catalog cat = SfMetaCatalogService.buildCatalog();

        // Try to locate a few common standard objects; do not fail the test if missing (perm differences).
        Set<String> common = new Set<String>{ 'Account', 'Contact', 'Case', 'Opportunity', 'Lead' };
        Set<String> found = new Set<String>();

        for (SfMetaCatalogService.ObjInfo o : cat.objects) {
            if (common.contains(o.apiName)) {
                found.add(o.apiName);
                // Basic sanity: these common objects should have some fields discovered
                System.assert(o.fields.size() > 0, o.apiName + ' should have fields');
            }
        }

        // At least one common object should be present in most orgs
        System.assert(found.size() > 0, 'Expected at least one common standard object in catalog');
    }

    @IsTest
    static void buildCatalog_listsAreTokenFriendly() {
        // This test is a soft guard: ensures lists are not null and can be JSON serialized without errors
        SfMetaCatalogService.Catalog cat = SfMetaCatalogService.buildCatalog();

        String jsonRepr = JSON.serialize(cat);
        System.assert(jsonRepr != null && jsonRepr.length() > 2, 'Catalog should be serializable to JSON');
    }
}
