import axios, { AxiosInstance } from 'axios';
import { AppConfig } from '../config/environment.js';

export interface RawCameraRecord {
  videoid: number;
  tieude: string;
  lienket: string;
  hinhthucid: number;
  kinhdo: number;
  vido: number;
  diachi: string;
}

export interface RawCameraResponse {
  code: number;
  message: string | null;
  data: RawCameraRecord[];
  totalrow?: number;
}

export interface CameraFetchOutcome {
  records: RawCameraRecord[] | null;
  /** True when the upstream rejected the access token (401/403). */
  authFailed: boolean;
}

export interface ITuongTacClient {
  fetchCameras(accessToken: string): Promise<CameraFetchOutcome>;
}

export class TuongTacClient implements ITuongTacClient {
  private readonly axiosInstance: AxiosInstance;

  constructor(private readonly config: AppConfig) {
    this.axiosInstance = axios.create({
      baseURL: this.config.tuongtac.baseUrl,
      timeout: 15000,
      validateStatus: () => true,
    });
  }

  /**
   * Fetch the live camera list from the Hue interaction portal using the
   * supplied access token. `authFailed` tells the caller to refresh via SSO.
   */
  public async fetchCameras(accessToken: string): Promise<CameraFetchOutcome> {
    try {
      const response = await this.axiosInstance.get<RawCameraResponse>('/dichvu/video', {
        params: {
          hinhthucid: this.config.tuongtac.hinhthucId,
          page: 1,
          perpage: this.config.tuongtac.perPage,
        },
        headers: {
          token: accessToken,
          accept: 'application/json, text/plain, */*',
          'accept-language': 'vi-VN,vi;q=0.9',
          'user-agent': 'Hues/381 CFNetwork/1568.200.51 Darwin/24.1.0',
        },
      });

      const code = response.data?.code;
      const authFailed =
        response.status === 401 ||
        response.status === 403 ||
        code === 401 ||
        code === 403;

      if (authFailed) {
        return { records: null, authFailed: true };
      }

      if (
        response.status !== 200 ||
        code !== 0 ||
        !Array.isArray(response.data.data)
      ) {
        return { records: null, authFailed: false };
      }

      return { records: response.data.data, authFailed: false };
    } catch {
      return { records: null, authFailed: false };
    }
  }
}
