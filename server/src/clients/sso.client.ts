import axios, { AxiosInstance } from 'axios';
import { AppConfig } from '../config/environment.js';

export interface RefreshedTokenPair {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
  refreshExpiresIn: number;
}

export interface RawTokenResponse {
  access_token: string;
  refresh_token?: string;
  expires_in?: number;
  refresh_expires_in?: number;
  error?: string;
}

export interface ISsoClient {
  refreshAccessToken(refreshToken: string): Promise<RefreshedTokenPair | null>;
}

export class SsoClient implements ISsoClient {
  private readonly axiosInstance: AxiosInstance;

  constructor(private readonly config: AppConfig) {
    this.axiosInstance = axios.create({
      baseURL: this.config.sso.baseUrl,
      timeout: 15000,
      validateStatus: () => true,
    });
  }

  /**
   * Exchange a refresh token for a new access token (Keycloak token endpoint).
   * The response also rotates the refresh token, so callers must persist both.
   * Returns null when the refresh itself fails.
   */
  public async refreshAccessToken(refreshToken: string): Promise<RefreshedTokenPair | null> {
    if (!refreshToken) {
      return null;
    }

    const body = new URLSearchParams({
      client_id: this.config.sso.clientId,
      grant_type: 'refresh_token',
      refresh_token: refreshToken,
    });

    try {
      const response = await this.axiosInstance.post<RawTokenResponse>(
        this.config.sso.tokenPath,
        body.toString(),
        {
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            accept: 'application/json, text/plain, */*',
            'accept-language': 'vi-VN,vi;q=0.9',
            'user-agent': 'Hues/381 CFNetwork/1568.200.51 Darwin/24.1.0',
          },
        }
      );

      if (response.status !== 200 || !response.data?.access_token) {
        return null;
      }

      return {
        accessToken: response.data.access_token,
        // Keycloak normally returns a rotated refresh token; keep the old one
        // if the server did not send a replacement.
        refreshToken: response.data.refresh_token || refreshToken,
        expiresIn: response.data.expires_in || 0,
        refreshExpiresIn: response.data.refresh_expires_in || 0,
      };
    } catch {
      return null;
    }
  }
}
