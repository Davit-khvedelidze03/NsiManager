import { LanguageService } from '../../services/language.service';
import { Component, computed, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';

@Component({
  imports: [RouterLink],
  templateUrl: './catalog.html',
  styleUrl: './catalog.css',
})
export class Catalog {
  protected readonly lang = inject(LanguageService);
  private readonly router = inject(Router);
  protected readonly query = signal('');
  protected readonly entries = computed(() => [
    {
      title: 'SP-122',
      description: this.lang.text('სატვირთო ვაგონების ნომრის დიაპაზონები და ტექნიკური მახასიათებლები.', 'Диапазоны номеров и технические характеристики грузовых вагонов.'),
      path: '/sp122',
    },
    {
      title: this.lang.text('ცვლილებების ისტორია', 'История изменений'),
      description: this.lang.text('SP-122-ის ჩანაწერების დამატება, რედაქტირება და წაშლა.', 'Добавление, изменение и удаление записей SP-122.'),
      path: '/sp122/history',
    },
  ]);

  protected readonly results = computed(() => {
    const query = this.query().trim().toLowerCase();
    return this.entries().filter(({ title, description }) =>
      `${title} ${description}`.toLowerCase().includes(query),
    );
  });

  protected openMatch(event: Event): void {
    event.preventDefault();
    const results = this.results();
    if (results.length === 1) void this.router.navigateByUrl(results[0].path);
  }
}
