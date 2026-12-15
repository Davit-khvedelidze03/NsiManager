import { environment } from '../../environments/environment';

/**
 * API-ის საბაზისო მისამართი.
 * დეველოპმენტისას `ng serve` მოთხოვნებს `/api`-ზე გადაამისამართებს http://localhost:5259-ზე (proxy.conf.json).
 */
export const API_URL = environment.apiUrl;
