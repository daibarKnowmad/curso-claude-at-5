import { Component, ElementRef, inject, OnInit, signal, viewChild } from '@angular/core'
import { FormsModule } from '@angular/forms'
import { ActivatedRoute, Router, RouterLink } from '@angular/router'
import { LucideAngularModule } from 'lucide-angular'
import { firstValueFrom } from 'rxjs'
import { DishStore } from '../../store/dish.store'
import { DishService } from '../../services/dish.service'
import { IngredientStore } from '../../../ingredients/store/ingredient.store'
import type { CreateDishDto, DishCategory } from '../../models/dish.model'

@Component({
  selector: 'app-dish-form',
  standalone: true,
  imports: [FormsModule, RouterLink, LucideAngularModule],
  templateUrl: './dish-form.component.html',
  styleUrl: './dish-form.component.css'
})
export class DishFormComponent implements OnInit {
  private readonly store = inject(DishStore)
  private readonly service = inject(DishService)
  readonly ingredientStore = inject(IngredientStore)
  private readonly route = inject(ActivatedRoute)
  private readonly router = inject(Router)

  isEditing = false
  dishId: string | null = null
  restaurantId: string = ''
  loading = signal(false)
  error = signal<string | null>(null)
  fieldErrors = signal<{ name?: string; price?: string }>({})
  announcement = signal('')

  private readonly nameInput = viewChild.required<ElementRef<HTMLInputElement>>('nameInput')
  private readonly priceInput = viewChild.required<ElementRef<HTMLInputElement>>('priceInput')
  private readonly ingredientSelect = viewChild.required<ElementRef<HTMLSelectElement>>('ingredientSelect')

  categories: DishCategory[] = ['entrante', 'principal', 'postre', 'bebida']

  form: CreateDishDto = {
    name: '',
    description: null,
    price: 0,
    category: 'principal',
    available: true,
    ingredients: []
  }

  newIngredientId = ''
  newIngredientQty = 1

  get pageTitle(): string {
    return this.isEditing ? 'Editar plato' : 'Nuevo plato'
  }

  get listUrl(): string {
    return `/restaurants/${this.restaurantId}/dishes`
  }

  getCategoryLabel(category: string): string {
    const labels: Record<string, string> = {
      'entrante': 'Entrante',
      'principal': 'Principal',
      'postre': 'Postre',
      'bebida': 'Bebida'
    }
    return labels[category] ?? category
  }

  ngOnInit(): void {
    this.restaurantId = this.route.parent?.snapshot.params['restaurantId'] ?? ''
    const id = this.route.snapshot.paramMap.get('id')

    if (this.restaurantId) {
      this.ingredientStore.loadByRestaurant(this.restaurantId)
    }

    if (id && this.restaurantId) {
      this.isEditing = true
      this.dishId = id
      this.loadDish()
    }
  }

  private async loadDish(): Promise<void> {
    this.loading.set(true)
    try {
      const dish = await firstValueFrom(this.service.getById(this.restaurantId, this.dishId!))
      this.form = {
        name: dish.name,
        description: dish.description,
        price: dish.price,
        category: dish.category,
        available: dish.available,
        ingredients: [...dish.ingredients]
      }
    } catch {
      this.error.set('No se pudo cargar el plato.')
    } finally {
      this.loading.set(false)
    }
  }

  addIngredient(): void {
    if (!this.newIngredientId) {
      this.announcement.set('Selecciona un ingrediente para añadirlo.')
      this.ingredientSelect().nativeElement.focus()
      return
    }
    if (!(this.newIngredientQty > 0)) {
      this.announcement.set('La cantidad debe ser mayor que cero.')
      return
    }
    const name = this.getIngredientName(this.newIngredientId)
    const exists = this.form.ingredients.find(i => i.ingredientId === this.newIngredientId)
    if (exists) {
      this.announcement.set(`${name} ya está en el plato.`)
      return
    }

    this.form.ingredients = [
      ...this.form.ingredients,
      { ingredientId: this.newIngredientId, quantity: this.newIngredientQty }
    ]
    this.announcement.set(`${name} añadido al plato.`)
    this.newIngredientId = ''
    this.newIngredientQty = 1
    this.ingredientSelect().nativeElement.focus()
  }

  removeIngredient(ingredientId: string): void {
    const name = this.getIngredientName(ingredientId)
    this.form.ingredients = this.form.ingredients.filter(i => i.ingredientId !== ingredientId)
    this.announcement.set(`${name} quitado del plato.`)
    // El botón pulsado desaparece: se lleva el foco a un sitio estable para no perderlo.
    this.ingredientSelect().nativeElement.focus()
  }

  private validate(): boolean {
    const errors: { name?: string; price?: string } = {}
    if (!this.form.name || this.form.name.trim() === '') {
      errors.name = 'Escribe el nombre del plato.'
    }
    if (this.form.price === null || this.form.price === undefined || isNaN(this.form.price) || this.form.price < 0) {
      errors.price = 'Escribe un precio igual o mayor que 0.'
    }
    this.fieldErrors.set(errors)

    if (errors.name) {
      this.nameInput().nativeElement.focus()
    } else if (errors.price) {
      this.priceInput().nativeElement.focus()
    }
    return !errors.name && !errors.price
  }

  getIngredientName(ingredientId: string): string {
    const ingredient = this.ingredientStore.ingredients().find(i => i.id === ingredientId)
    return ingredient ? `${ingredient.name} (${ingredient.unit})` : ingredientId
  }

  async onSubmit(): Promise<void> {
    if (this.loading()) return
    this.error.set(null)
    if (!this.validate()) return
    this.loading.set(true)
    try {
      if (this.isEditing && this.dishId) {
        await this.store.update(this.restaurantId, this.dishId, this.form)
      } else {
        await this.store.create(this.restaurantId, this.form)
      }
      this.router.navigate(['/restaurants', this.restaurantId, 'dishes'])
    } catch (err: any) {
      this.error.set(err?.error?.message ?? 'Error al guardar el plato.')
    } finally {
      this.loading.set(false)
    }
  }
}
