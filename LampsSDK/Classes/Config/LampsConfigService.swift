import Foundation

enum LampsConfigService {
    private static let path = "/api/v1/advertisement/config"
    private static let successCode = 0

    static func fetch(
        config: LampsSDKConfig,
        completion: @escaping (Result<LampsRemoteConfig, Error>) -> Void
    ) {
        guard var components = URLComponents(string: LampsEnvironmentStore.current.baseURL + path) else {
            completion(.failure(LampsSDKError.configURLError("配置接口地址无效").nsError))
            return
        }
        components.queryItems = [
            URLQueryItem(name: "appid", value: config.appId),
            URLQueryItem(name: "version", value: Lamps.sdkVersion),
            URLQueryItem(name: "idfa", value: LampsDeviceInfo.idfa),
            URLQueryItem(name: "idfv", value: LampsDeviceInfo.idfv),
            URLQueryItem(name: "os", value: LampsDeviceInfo.os),
            URLQueryItem(name: "userPortraits", value: userPortraitsQueryValue(config.userPortraits))
        ]
        guard let url = components.url else {
            completion(.failure(LampsSDKError.configURLError("配置接口 URL 组装失败").nsError))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        LampsRequestHeader.apply(&request)
        request.timeoutInterval = 15

        LampsSDKLog.debug("config request: \(url.absoluteString)", category: .startup)
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(LampsSDKError.configFetchError("配置请求失败: \(error.localizedDescription)").nsError))
                return
            }
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            guard let data = data, !data.isEmpty else {
                completion(.failure(LampsSDKError.configFetchError("配置响应为空, http=\(status)").nsError))
                return
            }
            do {
                let json = try JSONSerialization.jsonObject(with: data, options: [])
                guard let root = json as? [String: Any] else {
                    completion(.failure(LampsSDKError.configFetchError("配置响应格式错误").nsError))
                    return
                }
                guard let dataObject = root["data"] as? [String: Any],
                      let remote = LampsRemoteConfig.parse(from: dataObject) else {
                    completion(.failure(LampsSDKError.configFetchError("配置 data 解析失败").nsError))
                    return
                }
                LampsConfigCache.save(
                    dataDictionary: dataObject,
                    appId: config.appId,
                    environment: LampsEnvironmentStore.current
                )
                LampsSDKLog.debug(
                    "config ok slots=\(remote.rewardAdSlots.count) tokenLen=\(remote.token.count) cidLen=\(remote.cid.count) ip=\(remote.clientIp) gameCenter=\(!remote.gameCenterPage.isEmpty) gamePage=\(!remote.gamePlayPageTemplate.isEmpty) adTimeout=\(remote.adTimeoutTime)",
                    category: .startup
                )
                completion(.success(remote))
            } catch {
                completion(.failure(LampsSDKError.configFetchError("配置 JSON 解析失败: \(error.localizedDescription)").nsError))
            }
        }.resume()
    }

    /// 一个 query 值，JSON 字符串数组。空数组为 `[]`。
    private static func userPortraitsQueryValue(_ portraits: [String]) -> String {
        guard JSONSerialization.isValidJSONObject(portraits),
              let data = try? JSONSerialization.data(withJSONObject: portraits, options: []),
              let text = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return text
    }
}
