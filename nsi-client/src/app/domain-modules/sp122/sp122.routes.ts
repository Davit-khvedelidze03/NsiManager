import { Routes } from '@angular/router';
import { Sp122List } from './sp122-list/sp122-list';

export const SP122_ROUTES: Routes = [
  {
    path: 'history',
    loadComponent: () => import('./sp122-history/sp122-history').then((m) => m.Sp122History),
    title: 'SP-122-ის ისტორია · NSI ცნობარები',
  },
  { path: '', component: Sp122List, title: 'SP-122 · NSI ცნობარები' },
];
