/**
 * Test Class for DataModelResolverService
 * ---------------------------------------
 * Purpose:
 * Verify the functionality of the DataModelResolverService class.
 * This class uses the HttpCalloutMock interface to simulate responses from the
 * Models API, allowing for safe and reliable testing without making actual callouts.
 *
 * Mocking Strategy:
 * A dedicated mock class, ModelsAPIMock, implements HttpCalloutMock.
 * Test.setMock() is used in each test method to instruct the Apex runtime
 * to intercept the callout and use the mock response. This is the standard
 * pattern for testing Apex code that performs callouts.
 *
 * Test Coverage:
 * - testResolveToModel_Success: Simulates a successful API call with valid JSON output.
 * - testResolveToModel_EmptyResponse: Simulates a scenario where the model returns no content.
 * - testResolveToModel_ApiException: Simulates an API error to ensure robust error handling.
 */
@isTest
private class DataModelResolverServiceTest {

    /**
     * Mock implementation of HttpCalloutMock to simulate Models API responses.
     * This class returns a predefined HTTP response when a callout is made in the test context.
     */
    public class ModelsAPIMock implements HttpCalloutMock {
        protected Integer statusCode;
        protected String body;

        public ModelsAPIMock(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body = body;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(this.statusCode);
            res.setBody(this.body);
            res.setHeader('Content-Type', 'application/json');
            return res;
        }
    }

    /**
     * Test case for a successful resolution.
     * Verifies that the service correctly processes a valid JSON response from the model.
     */
    @isTest
    static void testResolveToModel_Success() {
        // 1. Setup Mock Response
        // This is the full, valid JSON structure the Models API expects for a successful response.
        // The service logic will parse this and extract the nested 'content' string.
        String nestedContent = '{"objects":[{"objectApiName":"Account","fields":[{"fieldApiName":"Name","value":"ACME Corp","rationale":"To capture the account name."}],"confidence":"high","rationale":"The user mentioned an account."}],"overallNotes":"Processed successfully."}';
        String mockSuccessBody = JSON.serialize(new Map<String, Object>{
            'id' => 'chat-123',
            'generationDetails' => new Map<String, Object>{
                'generations' => new List<Object>{
                    new Map<String, Object>{
                        'id' => 'gen-abc',
                        'content' => nestedContent,
                        'role' => 'assistant' // Added role to make the object complete
                    }
                }
            },
            'usage' => new Map<String, Object> { // Added usage metadata
                'promptTokenCount' => 10,
                'generationTokenCount' => 20,
                'totalTokenCount' => 30
            }
        });
        
        Test.setMock(HttpCalloutMock.class, new ModelsAPIMock(200, mockSuccessBody));

        // 2. Execute and Assert
        Test.startTest();
        String resultJson = DataModelResolverService.resolveToModelJson('Create account ACME Corp');
        Test.stopTest();
        
        System.assertNotEquals(null, resultJson, 'Result should not be null.');
        System.assertEquals(nestedContent, resultJson, 'The JSON from the service should match the extracted content from the mock response.');
    }

    /**
     * Test case for an empty or null response from the model.
     * Verifies that the service returns a valid, empty JSON structure.
     */
    @isTest
    static void testResolveToModel_EmptyResponse() {
        // 1. Setup Mock Response (with a valid structure but an empty 'generations' list)
        String mockEmptyBody = JSON.serialize(new Map<String, Object>{
            'id' => 'chat-456',
            'generationDetails' => new Map<String, Object>{
                'generations' => new List<Object>()
            },
             'usage' => new Map<String, Object> {
                'promptTokenCount' => 10,
                'generationTokenCount' => 0,
                'totalTokenCount' => 10
            }
        });
        Test.setMock(HttpCalloutMock.class, new ModelsAPIMock(200, mockEmptyBody));

        // 2. Execute and Assert
        Test.startTest();
        String resultJson = DataModelResolverService.resolveToModelJson('Some random text');
        Test.stopTest();

        // Verify that the service provides a default empty JSON envelope.
        String expectedJson = '{"objects":[],"overallNotes":"No content generated"}';
        System.assertEquals(expectedJson, resultJson, 'Should return a default empty JSON structure for an empty generation list.');
    }

    /**
     * Test case for an API exception (e.g., a 400 error).
     * Verifies that the service gracefully handles errors from the Models API.
     */
    @isTest
    static void testResolveToModel_ApiException() {
        // 1. Setup Mock Error Response
        // This mock provides the full error structure the API expects, including the required 'messageCode'.
        String mockErrorBody = JSON.serialize(new Map<String, Object>{
            'message' => 'The request is invalid.',
            'errorCode' => 'INVALID_REQUEST',
            'messageCode' => 'EINSTEIN_LLM_API_INVALID_REQUEST' // Added the missing messageCode
        });
        Test.setMock(HttpCalloutMock.class, new ModelsAPIMock(400, mockErrorBody));

        // 2. Execute and Assert
        Test.startTest();
        String resultJson = DataModelResolverService.resolveToModelJson('Trigger an error');
        Test.stopTest();

        // Verify that the service returns a JSON structure with an error message.
        String expectedJson = '{"objects":[],"overallNotes":"Models API error: 400"}';
        System.assertEquals(expectedJson, resultJson, 'Should return a structured error message on API failure.');
    }
}
