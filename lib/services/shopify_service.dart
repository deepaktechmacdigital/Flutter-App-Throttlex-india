import 'dart:convert';
import 'package:http/http.dart' as http;

typedef JsonMap = Map<String, dynamic>;
typedef JsonList = List<JsonMap>;

class ShopifyService {
  static const String _storeDomain = 'throttlexindia.com';

  // Apna actual Storefront API access token yahan daalein
  static const String _storefrontAccessToken = '393b779043e4e435e58472cda0bee105';

  static const String _apiVersion = '2026-10';

  static String? _customerAccountGraphqlUrl;

  static Uri get _endpoint => Uri.parse(
    'https://$_storeDomain/api/$_apiVersion/graphql.json',
  );

  static Future<JsonMap> _request(
      String query, {
        JsonMap variables = const {},
      }) async {
    final response = await http.post(
      _endpoint,
      headers: {
        'Content-Type': 'application/json',
        'X-Shopify-Storefront-Access-Token': _storefrontAccessToken,
      },
      body: jsonEncode({
        'query': query,
        'variables': variables,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Shopify API error: ${response.statusCode} ${response.body}',
      );
    }

    final result = jsonDecode(response.body) as JsonMap;

    if (result['errors'] != null) {
      throw Exception(
        'Shopify GraphQL error: ${result['errors']}',
      );
    }

    return result['data'] as JsonMap;
  }

  static Future<String> _getCustomerAccountGraphqlUrl() async {
    if (_customerAccountGraphqlUrl != null) return _customerAccountGraphqlUrl!;

    final res = await http.get(
      Uri.https(_storeDomain, '/.well-known/customer-account-api'),
    );

    if (res.statusCode != 200) {
      throw Exception('Customer account API endpoint not found.');
    }

    final data = jsonDecode(res.body) as JsonMap;
    final url = data['graphql_api']?.toString();
    if (url == null || url.isEmpty) {
      throw Exception('The customer account graphical URL is missing.');
    }

    _customerAccountGraphqlUrl = url;
    return url;
  }

  static Future<JsonMap> _customerAccountRequest(
      String accessToken,
      String query, {
        JsonMap variables = const {},
      }) async {
    final endpoint = await _getCustomerAccountGraphqlUrl();
    final response = await http.post(
      Uri.parse(endpoint),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': accessToken,
      },
      body: jsonEncode({
        'query': query,
        'variables': variables,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Customer Account API error: ${response.statusCode} ${response.body}',
      );
    }

    final result = jsonDecode(response.body) as JsonMap;

    if (result['errors'] != null) {
      throw Exception(
        'Shopify GraphQL error: ${result['errors']}',
      );
    }

    return result['data'] as JsonMap;
  }

  static bool _isLegacyStorefrontToken(String token) {
    return RegExp(r'^[a-f0-9]{32}$').hasMatch(token.trim());
  }

  static Future<JsonList> getMenu({
    String handle = 'main-menu',
  }) async {
    const query = r'''
      query GetMenu($handle: String!) {
        menu(handle: $handle) {
          id
          title
          items {
            id
            title
            type
            url
            items {
              id
              title
              type
              url
              items {
                id
                title
                type
                url
              }
            }
          }
        }
      }
    ''';

    final cleanHandle = handle.trim();
    final data = await _request(
      query,
      variables: {'handle': cleanHandle},
    );

    final menu = data['menu'] as JsonMap?;
    if (menu == null) {
      throw Exception(
        'Shopify par "$cleanHandle" The menu with a handle was not found.',
      );
    }

    final items = menu['items'] as List? ?? const [];
    return JsonList.from(items);
  }

  static Future<JsonList> getProducts({
    int first = 10,
  }) async {
    const query = r'''
      query GetProducts($first: Int!) {
        products(first: $first) {
          nodes {
            id
            title
            handle
            description
            availableForSale
            featuredImage {
              url
              altText
            }
            priceRange {
              minVariantPrice {
                amount
                currencyCode
              }
            }
            variants(first: 1) {
              nodes {
                id
                title
                availableForSale
              }
            }
          }
        }
      }
    ''';

    final data = await _request(
      query,
      variables: {'first': first},
    );

    return JsonList.from(
      data['products']['nodes'],
    );
  }

  static Future<JsonList> getCollections({
    int pageSize = 100,
  }) async {
    const query = r'''
      query GetCollections($first: Int!, $after: String) {
        collections(first: $first, after: $after) {
          nodes {
            id
            title
            handle
            description
            image {
              url
              altText
            }
          }
          pageInfo {
            hasNextPage
            endCursor
          }
        }
      }
    ''';

    final JsonList allCollections = [];
    String? cursor;
    bool hasNextPage = true;

    while (hasNextPage) {
      final data = await _request(
        query,
        variables: {
          'first': pageSize,
          'after': cursor,
        },
      );

      final result = data['collections'] as JsonMap;

      final nodes = JsonList.from(
        result['nodes'] as List,
      );

      allCollections.addAll(nodes);

      final pageInfo = result['pageInfo'] as JsonMap;

      hasNextPage = pageInfo['hasNextPage'] == true;
      cursor = pageInfo['endCursor']?.toString();

      if (hasNextPage && cursor == null) {
        throw Exception('Collections pagination cursor missing');
      }
    }

    return allCollections;
  }

  static Future<JsonList> getCollectionProducts({
    required String handle,
    int first = 20,
  }) async {
    const query = r'''
      query GetCollectionProducts(
        $handle: String!,
        $first: Int!
      ) {
        collection(handle: $handle) {
          id
          title
          handle
          products(first: $first) {
            nodes {
              id
              title
              handle
              availableForSale
              featuredImage {
                url
                altText
              }
              priceRange {
                minVariantPrice {
                  amount
                  currencyCode
                }
              }
              variants(first: 1) {
                nodes {
                  id
                  title
                  availableForSale
                }
              }
            }
          }
        }
      }
    ''';

    final cleanHandle = handle.trim();
    final data = await _request(
      query,
      variables: {
        'handle': cleanHandle,
        'first': first,
      },
    );

    final collection = data['collection'];

    if (collection == null) {
      throw Exception(
        'Shopify par "$cleanHandle" The collection with the handle was not found (or it is not published on the custom app channel).',
      );
    }

    return JsonList.from(
      collection['products']['nodes'],
    );
  }

  static Future<JsonList> searchProducts({
    required String searchText,
    int first = 20,
  }) async {
    const query = r'''
      query SearchProducts($query: String!, $first: Int!) {
        products(first: $first, query: $query) {
          nodes {
            id
            title
            handle
            availableForSale
            featuredImage {
              url
              altText
            }
            priceRange {
              minVariantPrice {
                amount
                currencyCode
              }
            }
            variants(first: 1) {
              nodes {
                id
                title
                availableForSale
              }
            }
          }
        }
      }
    ''';

    final cleanText = searchText.trim();
    if (cleanText.isEmpty) return [];

    final data = await _request(
      query,
      variables: {
        'query': cleanText,
        'first': first,
      },
    );

    return JsonList.from(
      data['products']['nodes'],
    );
  }

  static Future<String> loginCustomer({
    required String email,
    required String password,
  }) async {
    const query = r'''
      mutation CustomerLogin($input: CustomerAccessTokenCreateInput!) {
        customerAccessTokenCreate(input: $input) {
          customerAccessToken {
            accessToken
            expiresAt
          }
          customerUserErrors {
            message
          }
        }
      }
    ''';

    final data = await _request(
      query,
      variables: {
        'input': {
          'email': email.trim(),
          'password': password,
        },
      },
    );

    final result = data['customerAccessTokenCreate'] as JsonMap;
    final errors = result['customerUserErrors'] as List;

    if (errors.isNotEmpty) {
      throw Exception(errors.first['message'] ?? 'Login failed');
    }

    final tokenData = result['customerAccessToken'];
    if (tokenData == null || tokenData['accessToken'] == null) {
      throw Exception('The email or password is incorrect.');
    }

    return tokenData['accessToken'].toString();
  }

  static Future<void> registerCustomer({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
  }) async {
    const query = r'''
      mutation CustomerRegister($input: CustomerCreateInput!) {
        customerCreate(input: $input) {
          customer {
            id
            email
            phone
          }
          customerUserErrors {
            message
          }
        }
      }
    ''';

    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final formattedPhone = digits.isEmpty
        ? null
        : (digits.startsWith('+') ? digits : '+91$digits');

    final JsonMap input = {
      'firstName': firstName.trim(),
      'lastName': lastName.trim(),
      'email': email.trim(),
      'password': password,
      'acceptsMarketing': true,
    };

    if (formattedPhone != null) {
      input['phone'] = formattedPhone;
    }

    final data = await _request(
      query,
      variables: {'input': input},
    );

    final result = data['customerCreate'] as JsonMap;
    final errors = result['customerUserErrors'] as List;

    if (errors.isNotEmpty) {
      throw Exception(errors.first['message'] ?? 'Registration failed');
    }
  }

  static Future<JsonMap> getCustomer({
    required String accessToken,
  }) async {
    if (_isLegacyStorefrontToken(accessToken)) {
      const query = r'''
        query GetCustomer($token: String!) {
          customer(customerAccessToken: $token) {
            id
            firstName
            lastName
            email
            phone
          }
        }
      ''';

      final data = await _request(
        query,
        variables: {'token': accessToken},
      );

      final customer = data['customer'];
      if (customer == null) {
        throw Exception('Customer details not found.');
      }

      return customer as JsonMap;
    }

    const query = r'''
      query GetCustomerAccountProfile {
        customer {
          id
          firstName
          lastName
          emailAddress {
            emailAddress
          }
          phoneNumber {
            phoneNumber
          }
        }
      }
    ''';

    final data = await _customerAccountRequest(accessToken, query);
    final customer = data['customer'] as JsonMap?;
    if (customer == null) {
      throw Exception('Customer details not found.');
    }

    return {
      'id': customer['id'],
      'firstName': customer['firstName'],
      'lastName': customer['lastName'],
      'email': customer['emailAddress']?['emailAddress'],
      'phone': customer['phoneNumber']?['phoneNumber'],
    };
  }

  static Future<String> createCheckoutUrl({
    required JsonList lines,
    String? customerAccessToken,
  }) async {
    const query = r'''
      mutation CreateCart($input: CartInput!) {
        cartCreate(input: $input) {
          cart {
            id
            checkoutUrl
          }
          userErrors {
            field
            message
          }
        }
      }
    ''';

    final JsonMap input = {
      'lines': lines,
    };

    if (customerAccessToken != null && customerAccessToken.isNotEmpty) {
      input['buyerIdentity'] = {
        'customerAccessToken': customerAccessToken,
      };
    }

    final data = await _request(
      query,
      variables: {'input': input},
    );

    final result = data['cartCreate'] as JsonMap;
    final errors = result['userErrors'] as List;

    if (errors.isNotEmpty) {
      throw Exception(errors.first['message'] ?? 'Checkout could not be created');
    }

    final checkoutUrl = result['cart']?['checkoutUrl']?.toString();
    if (checkoutUrl == null || checkoutUrl.isEmpty) {
      throw Exception('Shopify checkout URL not found.');
    }

    return checkoutUrl;
  }

  static Future<JsonMap?> getProductByHandle(String handle) async {
    final cleanHandle = handle.trim();
    if (cleanHandle.isEmpty) return null;

    const String query = r'''
      query GetProductByHandle($handle: String!) {
        product(handle: $handle) {
          id
          title
          handle
          vendor
          description
          descriptionHtml
          availableForSale
          options {
            id
            name
            values
          }
          images(first: 15) {
            edges {
              node {
                url
                altText
              }
            }
          }
          variants(first: 50) {
            edges {
              node {
                id
                title
                availableForSale
                selectedOptions {
                  name
                  value
                }
                price {
                  amount
                  currencyCode
                }
                compareAtPrice {
                  amount
                  currencyCode
                }
                image {
                  url
                }
              }
            }
          }
        }
      }
    ''';

    final data = await _request(
      query,
      variables: {'handle': cleanHandle},
    );

    return data['product'] as JsonMap?;
  }

  static Future<JsonMap> getShopPolicies() async {
    const String query = r'''
      query GetShopPolicies {
        shop {
          privacyPolicy {
            title
            body
          }
          termsOfService {
            title
            body
          }
          shippingPolicy {
            title
            body
          }
          refundPolicy {
            title
            body
          }
        }
        cookiesPage: page(handle: "cookies-policy") {
          title
          body
        }
      }
    ''';

    final data = await _request(query);
    return data;
  }

  static Future<void> sendPasswordResetEmail(String email) async {
    const query = r'''
      mutation RecoverCustomer($email: String!) {
        customerRecover(email: $email) {
          customerUserErrors {
            message
          }
        }
      }
    ''';

    final data = await _request(
      query,
      variables: {'email': email.trim()},
    );

    final errors =
        data['customerRecover']?['customerUserErrors'] as List? ?? [];
    if (errors.isNotEmpty) {
      throw Exception(
        errors.first['message'] ?? 'There was a problem sending the reset email.',
      );
    }
  }

  static Future<String?> resetPasswordByUrl({
    required String resetUrl,
    required String password,
  }) async {
    final uri = Uri.tryParse(resetUrl.trim());
    String customerId = '';
    String resetToken = '';

    if (uri != null && uri.pathSegments.length >= 2) {
      final resetIdx = uri.pathSegments.indexOf('reset');
      if (resetIdx >= 0 && uri.pathSegments.length > resetIdx + 2) {
        final rawId = uri.pathSegments[resetIdx + 1];
        resetToken = uri.pathSegments[resetIdx + 2];
        customerId = rawId.startsWith('gid://')
            ? rawId
            : 'gid://shopify/Customer/$rawId';
      }
    }

    if (customerId.isEmpty || resetToken.isEmpty) {
      return null;
    }

    const query = r'''
      mutation ResetCustomerPassword(
        $id: ID!,
        $input: CustomerResetInput!
      ) {
        customerReset(id: $id, input: $input) {
          customerAccessToken {
            accessToken
          }
          customerUserErrors {
            message
          }
        }
      }
    ''';

    final data = await _request(
      query,
      variables: {
        'id': customerId,
        'input': {
          'password': password,
          'resetToken': resetToken,
        },
      },
    );

    final result = data['customerReset'] as JsonMap? ?? {};
    final errors = result['customerUserErrors'] as List? ?? [];
    if (errors.isNotEmpty) {
      throw Exception(
        errors.first['message'] ?? 'The password could not be reset.',
      );
    }

    return result['customerAccessToken']?['accessToken']?.toString();
  }

  static Future<JsonList> getCustomerOrders({
    required String accessToken,
    int first = 15,
  }) async {
    if (_isLegacyStorefrontToken(accessToken)) {
      const query = r'''
        query GetCustomerOrders($token: String!, $first: Int!) {
          customer(customerAccessToken: $token) {
            orders(first: $first, sortKey: PROCESSED_AT, reverse: true) {
              nodes {
                id
                orderNumber
                processedAt
                financialStatusText: financialStatus
                fulfillmentStatusText: fulfillmentStatus
                subtotalPrice {
                  amount
                  currencyCode
                }
                totalShippingPrice {
                  amount
                  currencyCode
                }
                totalTax {
                  amount
                  currencyCode
                }
                totalPrice {
                  amount
                  currencyCode
                }
                discountApplications(first: 10) {
                  nodes {
                    __typename
                    value {
                      ... on MoneyV2 {
                        amount
                        currencyCode
                      }
                      ... on PricingPercentageValue {
                        percentage
                      }
                    }
                    ... on DiscountCodeApplication {
                      code
                    }
                    ... on AutomaticDiscountApplication {
                      title
                    }
                    ... on ManualDiscountApplication {
                      title
                    }
                  }
                }
                lineItems(first: 20) {
                  nodes {
                    title
                    quantity
                    originalTotalPrice {
                      amount
                      currencyCode
                    }
                    discountedTotalPrice {
                      amount
                      currencyCode
                    }
                    discountAllocations {
                      allocatedAmount {
                        amount
                        currencyCode
                      }
                      discountApplication {
                        __typename
                        ... on DiscountCodeApplication {
                          code
                        }
                        ... on AutomaticDiscountApplication {
                          title
                        }
                        ... on ManualDiscountApplication {
                          title
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      ''';

      final data = await _request(
        query,
        variables: {
          'token': accessToken,
          'first': first,
        },
      );

      final nodes = data['customer']?['orders']?['nodes'];
      if (nodes is List) {
        return JsonList.from(nodes);
      }
      return [];
    }

    const queryWithDiscountsAndFulfillments = r'''
      query GetCustomerAccountOrdersFull($first: Int!) {
        customer {
          orders(first: $first, sortKey: PROCESSED_AT, reverse: true) {
            nodes {
              id
              name
              number
              processedAt
              financialStatus
              fulfillmentStatus
              subtotal {
                amount
                currencyCode
              }
              totalShipping {
                amount
                currencyCode
              }
              totalTax {
                amount
                currencyCode
              }
              totalPrice {
                amount
                currencyCode
              }
              shippingLine {
                title
                originalPrice {
                  amount
                  currencyCode
                }
              }
              discountApplications(first: 10) {
                nodes {
                  __typename
                  value {
                    __typename
                    ... on MoneyV2 {
                      amount
                      currencyCode
                    }
                    ... on PricingPercentageValue {
                      percentage
                    }
                  }
                  ... on DiscountCodeApplication {
                    code
                  }
                  ... on AutomaticDiscountApplication {
                    title
                  }
                  ... on ManualDiscountApplication {
                    title
                  }
                }
              }
              shippingAddress {
                firstName
                lastName
                address1
                address2
                city
                province
                country
                zip
                phoneNumber
              }
              fulfillments(first: 5) {
                nodes {
                  id
                  status
                  latestShipmentStatus
                  updatedAt
                  trackingInformation {
                    company
                    number
                    url
                  }
                }
              }
              lineItems(first: 20) {
                nodes {
                  title
                  variantTitle
                  quantity
                  image {
                    url
                  }
                  totalPrice {
                    amount
                    currencyCode
                  }
                  discountAllocations {
                    allocatedAmount {
                      amount
                      currencyCode
                    }
                    discountApplication {
                      __typename
                      ... on DiscountCodeApplication {
                        code
                      }
                      ... on AutomaticDiscountApplication {
                        title
                      }
                      ... on ManualDiscountApplication {
                        title
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    ''';

    const queryWithFulfillments = r'''
      query GetCustomerAccountOrders($first: Int!) {
        customer {
          orders(first: $first, sortKey: PROCESSED_AT, reverse: true) {
            nodes {
              id
              name
              number
              processedAt
              financialStatus
              fulfillmentStatus
              subtotal {
                amount
                currencyCode
              }
              totalShipping {
                amount
                currencyCode
              }
              totalTax {
                amount
                currencyCode
              }
              totalPrice {
                amount
                currencyCode
              }
              shippingAddress {
                firstName
                lastName
                address1
                address2
                city
                province
                country
                zip
                phoneNumber
              }
              fulfillments(first: 5) {
                nodes {
                  id
                  status
                  latestShipmentStatus
                  updatedAt
                  trackingInformation {
                    company
                    number
                    url
                  }
                }
              }
              lineItems(first: 20) {
                nodes {
                  title
                  variantTitle
                  quantity
                  image {
                    url
                  }
                  totalPrice {
                    amount
                    currencyCode
                  }
                }
              }
            }
          }
        }
      }
    ''';

    const queryFallback = r'''
      query GetCustomerAccountOrdersBasic($first: Int!) {
        customer {
          orders(first: $first, sortKey: PROCESSED_AT, reverse: true) {
            nodes {
              id
              name
              number
              processedAt
              financialStatus
              fulfillmentStatus
              subtotal {
                amount
                currencyCode
              }
              totalShipping {
                amount
                currencyCode
              }
              totalTax {
                amount
                currencyCode
              }
              totalPrice {
                amount
                currencyCode
              }
              shippingAddress {
                firstName
                lastName
                address1
                address2
                city
                province
                country
                zip
                phoneNumber
              }
              lineItems(first: 20) {
                nodes {
                  title
                  variantTitle
                  quantity
                  image {
                    url
                  }
                  totalPrice {
                    amount
                    currencyCode
                  }
                }
              }
            }
          }
        }
      }
    ''';

    JsonMap data;
    try {
      data = await _customerAccountRequest(
        accessToken,
        queryWithDiscountsAndFulfillments,
        variables: {'first': first},
      );
    } catch (_) {
      try {
        data = await _customerAccountRequest(
          accessToken,
          queryWithFulfillments,
          variables: {'first': first},
        );
      } catch (_) {
        data = await _customerAccountRequest(
          accessToken,
          queryFallback,
          variables: {'first': first},
        );
      }
    }

    final nodes = data['customer']?['orders']?['nodes'];
    if (nodes is List) {
      return nodes.map<JsonMap>((raw) {
        final o = Map<String, dynamic>.from(raw as Map);
        return {
          'id': o['id'],
          'name': o['name'],
          'orderNumber': o['number'],
          'processedAt': o['processedAt'],
          'financialStatusText': o['financialStatus'],
          'fulfillmentStatusText': o['fulfillmentStatus'],
          'subtotal': o['subtotal'],
          'totalShipping': o['totalShipping'],
          'totalTax': o['totalTax'],
          'totalPrice': o['totalPrice'],
          'shippingLine': o['shippingLine'],
          'discountApplications': o['discountApplications'],
          'shippingAddress': o['shippingAddress'],
          'fulfillments': o['fulfillments'],
          'lineItems': o['lineItems'],
        };
      }).toList();
    }
    return [];
  }

  static Future<String?> getFirstVariantIdByProductId(String productId) async {
    const query = r'''
      query GetFirstVariantByProductId($id: ID!) {
        product(id: $id) {
          variants(first: 1) {
            nodes {
              id
            }
          }
        }
      }
    ''';

    final data = await _request(query, variables: {'id': productId});
    final nodes = data['product']?['variants']?['nodes'] as List?;
    if (nodes != null && nodes.isNotEmpty) {
      return nodes.first['id']?.toString();
    }
    return null;
  }
}