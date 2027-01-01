// ignore_for_file: avoid_print, use_build_context_synchronously

import 'dart:convert';
import 'dart:io';

import 'package:folio/api/providers/database_provider.dart';
import 'package:folio/api/providers/user_provider.dart';
import 'package:folio/api/providers/status_provider.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/models/user.dart';
import 'package:folio_kreta_api/client/api.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart' as http;
import 'dart:async';

class KretaClient {
  String? accessToken;
  String? refreshToken;
  String? idToken;
  String? userAgent;
  String? idpApplicationCookie;
  late http.Client client;

  late final SettingsProvider _settings;
  late final UserProvider _user;
  late final DatabaseProvider _database;
  late final StatusProvider _status;

  Future<String?>? _refreshFuture;

  KretaClient({
    this.accessToken,
    required SettingsProvider settings,
    required UserProvider user,
    required DatabaseProvider database,
    required StatusProvider status,
  })  : _settings = settings,
        _user = user,
        _database = database,
        _status = status,
        userAgent = settings.config.userAgent {
    var ioclient = HttpClient();
    ioclient.badCertificateCallback = _checkCerts;
    client = http.IOClient(ioclient);
  }

  bool _checkCerts(X509Certificate cert, String host, int port) {
    return _settings.developerMode;
  }

  Future<dynamic> getAPI(
    String url, {
    Map<String, String>? headers,
    bool autoHeader = true,
    bool json = true,
    bool rawResponse = false,
  }) async {
    Map<String, String> headerMap;

    if (rawResponse) json = false;

    if (headers != null) {
      headerMap = headers;
    } else {
      headerMap = {};
    }

    if (accessToken == null || accessToken == '') {
      accessToken = _user.user?.accessToken;
    }

    try {
      http.Response? res;

      for (int i = 0; i < 2; i++) {
        if (autoHeader) {
          if (!headerMap.containsKey("authorization") && accessToken != null) {
            headerMap["authorization"] = "Bearer $accessToken";
          }
          if (!headerMap.containsKey("user-agent")) {
            headerMap["user-agent"] = KretaAPI.userAgent;
          }
          if (!headerMap.containsKey("apiKey") &&
              !url.contains("idp.e-kreta.hu")) {
            headerMap["apiKey"] = "21ff6c25-d1da-4a68-a811-c881a6057463";
          }
        }

        res = await client.get(Uri.parse(url), headers: headerMap)
            .timeout(const Duration(milliseconds: 20000));
        _status.triggerRequest(res);

        if (res.statusCode == 401) {
          headerMap.remove("authorization");
          await refreshLogin(force: true);
        } else {
          break;
        }

        // Wait before retrying
        await Future.delayed(const Duration(milliseconds: 1500));
      }

      if (res == null) throw "Login error";
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw "HTTP ${res.statusCode}";
      }
      if (res.body == 'invalid_grant' || res.body.replaceAll(' ', '') == '') {
        throw "Auth error";
      }

      if (json) {
        return jsonDecode(res.body);
      } else if (rawResponse) {
        return res.bodyBytes;
      } else {
        return res.body;
      }
    } on http.ClientException catch (error) {
      print(
          "ERROR: KretaClient.getAPI ($url) ClientException: ${error.message}");
    } catch (error) {
      print("ERROR: KretaClient.getAPI ($url) ${error.runtimeType}: $error");
    }
  }

  Future<dynamic> postAPI(
    String url, {
    Map<String, String>? headers,
    bool autoHeader = true,
    bool json = true,
    bool retryOn401 = true,
    Object? body,
  }) async {
    Map<String, String> headerMap;

    if (headers != null) {
      headerMap = headers;
    } else {
      headerMap = {};
    }

    if (accessToken == null || accessToken == '') {
      accessToken = _user.user?.accessToken;
    }

    try {
      http.Response? res;

      for (int i = 0; i < 2; i++) {
        if (autoHeader) {
          if (!headerMap.containsKey("authorization") && accessToken != null) {
            headerMap["authorization"] = "Bearer $accessToken";
          }
          if (!headerMap.containsKey("user-agent")) {
            headerMap["user-agent"] = KretaAPI.userAgent;
          }
          if (!headerMap.containsKey("content-type")) {
            headerMap["content-type"] = "application/json";
          }
          if (!headerMap.containsKey("apiKey") &&
              !url.contains("idp.e-kreta.hu")) {
            headerMap["apiKey"] = "21ff6c25-d1da-4a68-a811-c881a6057463";
          }
          if (url.contains('kommunikacio/uzenetek')) {
            headerMap["X-Uzenet-Lokalizacio"] = "hu-HU";
          }
        }

        res = await client.post(Uri.parse(url), headers: headerMap, body: body)
            .timeout(const Duration(milliseconds: 20000));
        if (res.statusCode == 401 && retryOn401) {
          headerMap.remove("authorization");
          await refreshLogin(force: true);
        } else {
          break;
        }

        // Wait before retrying
        await Future.delayed(const Duration(milliseconds: 1500));
      }

      if (res == null) throw "Login error";

      if (json) {
        return jsonDecode(res.body);
      } else {
        return res.body;
      }
    } on http.ClientException catch (error) {
      print(
          "ERROR: KretaClient.postAPI ($url) ClientException: ${error.message}");
    } catch (error) {
      print("ERROR: KretaClient.postAPI ($url) ${error.runtimeType}: $error");
    }
  }

  Future<dynamic> deleteAPI(
    String url, {
    Map<String, String>? headers,
    bool autoHeader = true,
  }) async {
    Map<String, String> headerMap = headers ?? {};

    if (accessToken == null || accessToken == '') {
      accessToken = _user.user?.accessToken;
    }

    try {
      http.Response? res;

      for (int i = 0; i < 2; i++) {
        if (autoHeader) {
          if (!headerMap.containsKey("authorization") && accessToken != null) {
            headerMap["authorization"] = "Bearer $accessToken";
          }
          if (!headerMap.containsKey("user-agent")) {
            headerMap["user-agent"] = KretaAPI.userAgent;
          }
          if (!headerMap.containsKey("apiKey") &&
              !url.contains("idp.e-kreta.hu")) {
            headerMap["apiKey"] = "21ff6c25-d1da-4a68-a811-c881a6057463";
          }
        }

        res = await client.delete(Uri.parse(url), headers: headerMap)
            .timeout(const Duration(milliseconds: 20000));
        _status.triggerRequest(res);

        if (res.statusCode == 401) {
          headerMap.remove("authorization");
          await refreshLogin(force: true);
        } else {
          break;
        }

        await Future.delayed(const Duration(milliseconds: 1500));
      }

      if (res == null) throw "Login error";
      return res.statusCode;
    } on http.ClientException catch (error) {
      print(
          "ERROR: KretaClient.deleteAPI ($url) ClientException: ${error.message}");
    } catch (error) {
      print(
          "ERROR: KretaClient.deleteAPI ($url) ${error.runtimeType}: $error");
    }
  }

  Future<dynamic> postFormAPI(
    String url, {
    Map<String, String>? headers,
    bool autoHeader = true,
    Map<String, String>? formFields,
  }) async {
    Map<String, String> headerMap = headers ?? {};

    if (accessToken == null || accessToken == '') {
      accessToken = _user.user?.accessToken;
    }

    try {
      http.Response? res;

      for (int i = 0; i < 2; i++) {
        if (autoHeader) {
          if (!headerMap.containsKey("authorization") && accessToken != null) {
            headerMap["authorization"] = "Bearer $accessToken";
          }
          if (!headerMap.containsKey("user-agent")) {
            headerMap["user-agent"] = KretaAPI.userAgent;
          }
          headerMap["content-type"] =
              "application/x-www-form-urlencoded; charset=UTF-8";
          if (!headerMap.containsKey("apiKey") &&
              !url.contains("idp.e-kreta.hu")) {
            headerMap["apiKey"] = "21ff6c25-d1da-4a68-a811-c881a6057463";
          }
        }

        final encoded = (formFields ?? {})
            .entries
            .map((e) =>
                "${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}")
            .join("&");

        res = await client
            .post(Uri.parse(url), headers: headerMap, body: encoded)
            .timeout(const Duration(milliseconds: 20000));
        _status.triggerRequest(res);

        if (res.statusCode == 401) {
          headerMap.remove("authorization");
          await refreshLogin(force: true);
        } else {
          break;
        }

        await Future.delayed(const Duration(milliseconds: 1500));
      }

      if (res == null) throw "Login error";
      return res.statusCode;
    } on http.ClientException catch (error) {
      print(
          "ERROR: KretaClient.postFormAPI ($url) ClientException: ${error.message}");
    } catch (error) {
      print(
          "ERROR: KretaClient.postFormAPI ($url) ${error.runtimeType}: $error");
    }
  }

  Future<dynamic> sendFilesAPI(
    String url, {
    Map<String, String>? headers,
    bool autoHeader = true,
    Map<String, String>? body,
  }) async {
    Map<String, String> headerMap;

    if (headers != null) {
      headerMap = headers;
    } else {
      headerMap = {};
    }

    if (accessToken == null || accessToken == '') {
      accessToken = _user.user?.accessToken;
    }

    try {
      http.StreamedResponse? res;

      for (int i = 0; i < 3; i++) {
        if (autoHeader) {
          if (!headerMap.containsKey("authorization") && accessToken != null) {
            headerMap["authorization"] = "Bearer $accessToken";
          }
          if (!headerMap.containsKey("user-agent")) {
            headerMap["user-agent"] = KretaAPI.userAgent;
          }
          if (!headerMap.containsKey("content-type")) {
            headerMap["content-type"] = "multipart/form-data";
          }
          if (!headerMap.containsKey("apiKey") &&
              !url.contains("idp.e-kreta.hu")) {
            headerMap["apiKey"] = "21ff6c25-d1da-4a68-a811-c881a6057463";
          }
          if (url.contains('kommunikacio/uzenetek')) {
            headerMap["X-Uzenet-Lokalizacio"] = "hu-HU";
          }
        }

        var request = http.MultipartRequest("POST", Uri.parse(url));

        // request.files.add(value)

        request.fields.addAll(body ?? {});
        request.headers.addAll(headerMap);

        res = await request.send();

        if (res.statusCode == 401) {
          headerMap.remove("authorization");
          await refreshLogin(force: true);
        } else {
          break;
        }
      }

      if (res == null) throw "Login error";

      print(res.statusCode);

      return res.statusCode;
    } on http.ClientException catch (error) {
      print(
          "ERROR: KretaClient.postAPI ($url) ClientException: ${error.message}");
    } catch (error) {
      print("ERROR: KretaClient.postAPI ($url) ${error.runtimeType}: $error");
    }
  }

  Future<String?> refreshLogin({bool force = false}) {
    if (_refreshFuture != null) return _refreshFuture!;

    final future = _doRefreshLogin(force: force);
    _refreshFuture = future;
    future.whenComplete(() {
      if (identical(_refreshFuture, future)) {
        _refreshFuture = null;
      }
    });
    return future;
  }

  Future<String?> _doRefreshLogin({bool force = false}) async {
    User? loginUser = _user.user;
    if (loginUser == null) return null;

    Map<String, String> headers = {
      "content-type": "application/x-www-form-urlencoded; charset=UTF-8",
      "accept": "*/*",
      "user-agent": KretaAPI.userAgent,
    };

    if (_settings.presentationMode) {
      print("DEBUG: refreshLogin: ${loginUser.id}");
    } else {
      print("DEBUG: refreshLogin: ${loginUser.id} ${loginUser.name}");
    }

    final previousAccessToken = accessToken;

    // the background notification check may have refreshed the login since
    // this account was loaded; the old refresh token no longer works then
    final stored = await _database.query.getUser(loginUser.id);
    if (stored != null && stored.refreshToken.isNotEmpty) {
      loginUser.accessToken = stored.accessToken;
      loginUser.refreshToken = stored.refreshToken;
      loginUser.accessTokenExpire = stored.accessTokenExpire;
      accessToken = stored.accessToken;
      refreshToken = stored.refreshToken;
    }

    refreshToken ??= loginUser.refreshToken;

    final tokenUpdatedFromDb =
        accessToken != null && accessToken != previousAccessToken;
    if ((!force || tokenUpdatedFromDb) &&
        !DateTime.now().isAfter(loginUser.accessTokenExpire)) {
      return 'success';
    }

    if (refreshToken != null) {
      // print("REFRESHING LOGIN");
      Map? res = await postAPI(
        KretaAPI.login,
        headers: headers,
        autoHeader: false,
        retryOn401: false,
        body: User.refreshBody(
          refreshToken: loginUser.refreshToken,
          instituteCode: loginUser.instituteCode,
        ),
      );
      if (res != null) {
        if (res.containsKey("error")) {
          // remove user if refresh token expired
          if (res["error"] == "invalid_grant") {
            // remove user from app
            // _user.removeUser(loginUser.id);
            // await _database.store.removeUser(loginUser.id);

            print("invalid refresh token (invalid_grant)");

            // return error
            return "refresh_token_expired";
          }
        }

        bool userUpdated = false;
        if (res.containsKey("access_token")) {
          accessToken = res["access_token"];
          loginUser.accessToken = res["access_token"];
          loginUser.accessTokenExpire =
              DateTime.now().add(Duration(seconds: (res["expires_in"] - 30)));
          userUpdated = true;
        }
        if (res.containsKey("refresh_token")) {
          refreshToken = res["refresh_token"];
          loginUser.refreshToken = res["refresh_token"];
          userUpdated = true;
        }
        if (userUpdated) {
          await _database.store.storeUser(loginUser);
          _user.refresh();
        }
        if (res.containsKey("id_token")) {
          idToken = res["id_token"];
        }
        print('successful refresh');

        return 'success';
      } else {
        return null;
      }
    } else {
      return null;
    }

    // return null;
  }

  Future<void> logout() async {
    User? loginUser = _user.user;
    if (loginUser == null) return;

    final token = refreshToken ?? loginUser.refreshToken;
    if (token.isEmpty) return;

    Map<String, String> headers = {
      "content-type": "application/x-www-form-urlencoded",
    };

    await postAPI(
      KretaAPI.logout,
      headers: headers,
      autoHeader: false,
      retryOn401: false,
      body: User.logoutBody(
        refreshToken: token,
      ),
      json: false,
    );
  }
}
