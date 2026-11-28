import { AppConfig } from '../config/environment.js';
import {
  CameraFetchOutcome,
  ITuongTacClient,
  RawCameraRecord,
} from '../clients/tuongtac.client.js';
import { ISsoClient } from '../clients/sso.client.js';
import {
  CameraSyncResult,
  ICameraRepository,
  IStateCacheRepository,
} from '../repositories/interfaces.js';
import { CameraData, CameraInput } from '../types/index.js';

export interface ICameraService {
  getCameras(): Promise<CameraData[]>;
  syncCameras(force?: boolean): Promise<CameraSyncResult>;
}

export class CameraService implements ICameraService {
  private readonly accessTokenKey = 'TUONGTAC_ACCESS_TOKEN';
  private readonly refreshTokenKey = 'TUONGTAC_REFRESH_TOKEN';
  private readonly lastSyncKey = 'CAMERA_LAST_SYNC_AT';

  constructor(
    private readonly tuongTacClient: ITuongTacClient,
    private readonly ssoClient: ISsoClient,
    private readonly cameraRepository: ICameraRepository,
    private readonly cacheRepository: IStateCacheRepository,
    private readonly config: AppConfig
  ) {}

  /** Always served from SQLite; GET never hits tuongtac.hue.gov.vn. */
  public async getCameras(): Promise<CameraData[]> {
    return this.cameraRepository.getAllCameras();
  }

  /**
   * Refresh the stored camera list at most once every `syncIntervalDays`.
   * If the upstream rejects the access token, exchange the refresh token at
   * the Hue SSO endpoint, persist the rotated pair, and retry once.
   * Failures are returned (never thrown) so cron cannot break alerting.
   */
  public async syncCameras(force: boolean = false): Promise<CameraSyncResult> {
    const lastSyncAt = await this.cacheRepository.get<string>(this.lastSyncKey);
    const base: CameraSyncResult = {
      fetched: 0,
      inserted: 0,
      updated: 0,
      unchanged: 0,
      syncedAt: new Date().toISOString(),
      lastSyncAt,
    };

    const elapsed = lastSyncAt ? Date.now() - Date.parse(lastSyncAt) : NaN;
    const intervalMs = this.config.tuongtac.syncIntervalDays * 24 * 60 * 60 * 1000;
    if (!force && Number.isFinite(elapsed) && elapsed < intervalMs) {
      return { ...base, skipped: true };
    }

    let fetchResult: { outcome: CameraFetchOutcome; refreshedToken: boolean };
    try {
      const accessToken =
        (await this.cacheRepository.get<string>(this.accessTokenKey)) ||
        this.config.tuongtac.token;
      fetchResult = await this.fetchWithTokenRefresh(accessToken);
    } catch {
      return { ...base, error: 'Failed to fetch camera list from upstream' };
    }

    const { outcome, refreshedToken } = fetchResult;
    if (!outcome.records) {
      return {
        ...base,
        refreshedToken,
        error: outcome.authFailed
          ? 'Access token expired and SSO refresh failed'
          : 'Upstream camera list is unavailable',
      };
    }

    const records = this.normalize(outcome.records);
    if (records.length === 0) {
      return { ...base, fetched: outcome.records.length, refreshedToken };
    }

    try {
      const saved = await this.cameraRepository.upsertCameras(records);
      await this.cacheRepository.set(this.lastSyncKey, saved.syncedAt);
      return { ...saved, lastSyncAt, refreshedToken };
    } catch {
      return {
        ...base,
        fetched: records.length,
        refreshedToken,
        error: 'Failed to save camera list',
      };
    }
  }

  private async fetchWithTokenRefresh(
    accessToken: string
  ): Promise<{ outcome: CameraFetchOutcome; refreshedToken: boolean }> {
    let outcome = await this.tuongTacClient.fetchCameras(accessToken);
    if (!outcome.authFailed) {
      return { outcome, refreshedToken: false };
    }

    const refreshToken =
      (await this.cacheRepository.get<string>(this.refreshTokenKey)) ||
      this.config.tuongtac.refreshToken;
    const pair = await this.ssoClient.refreshAccessToken(refreshToken);
    if (!pair) {
      return { outcome, refreshedToken: false };
    }

    // Persist the rotated pair so restarts do not reuse a stale token.
    await Promise.all([
      this.cacheRepository.set(this.accessTokenKey, pair.accessToken),
      this.cacheRepository.set(this.refreshTokenKey, pair.refreshToken),
    ]);

    outcome = await this.tuongTacClient.fetchCameras(pair.accessToken);
    return { outcome, refreshedToken: true };
  }

  private normalize(raw: RawCameraRecord[]): CameraInput[] {
    const seen = new Set<number>();
    const records: CameraInput[] = [];

    for (const item of raw) {
      const videoid = Number(item.videoid);
      const lienket = typeof item.lienket === 'string' ? item.lienket.trim() : '';
      // Skip malformed rows rather than writing an unusable stream URL.
      if (!Number.isFinite(videoid) || !lienket || seen.has(videoid)) {
        continue;
      }
      seen.add(videoid);
      records.push({
        videoid,
        tieude: typeof item.tieude === 'string' ? item.tieude : '',
        lienket,
        hinhthucid: Number(item.hinhthucid) || 0,
        kinhdo: Number(item.kinhdo) || 0,
        vido: Number(item.vido) || 0,
        diachi: typeof item.diachi === 'string' ? item.diachi : '',
      });
    }

    return records;
  }
}
