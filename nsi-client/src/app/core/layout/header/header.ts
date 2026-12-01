import { LanguageService } from '../../services/language.service';
import { Component, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import { RoleService } from '../../services/role.service';

@Component({
  selector: 'app-header',
  imports: [RouterLink],
  templateUrl: './header.html',
  styleUrl: './header.css',
})
export class Header {
  protected readonly lang = inject(LanguageService);
  protected readonly roles = inject(RoleService);
}
