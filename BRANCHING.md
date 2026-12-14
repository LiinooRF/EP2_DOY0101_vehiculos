# Cómo trabajamos con ramas

Este documento explica la estrategia de ramas del repo, cómo nombramos las cosas y cómo
escribimos commits y PRs. Si vas a contribuir, léelo antes de crear tu primera rama.

## La estrategia: Git Flow (versión simplificada)

Usamos **Git Flow** con cuatro tipos de rama:

| Rama | Para qué es | Nace de | Vuelve a | Vive |
|---|---|---|---|---|
| `main` | Lo que está en producción. Cada merge a main despliega en ECS | — | — | siempre |
| `develop` | Integración: aquí se juntan los features antes de salir | `main` | `main` (con PR de release) | siempre |
| `feature/<nombre>` | Una funcionalidad nueva o un cambio que no es urgente | `develop` | `develop` | hasta el merge |
| `hotfix/<nombre>` | Un arreglo urgente de algo que ya está en producción | `main` | `main` **y** `develop` | hasta el merge |

Nadie pushea directo a `main` ni a `develop`: todo entra por pull request y con el pipeline en verde.

Lo que dejamos fuera de Git Flow clásico son las ramas `release/*`. Somos dos personas y
no mantenemos versiones en paralelo, así que el PR de `develop` a `main` cumple ese papel:
es el momento en que revisamos lo que va a salir.

### Por qué Git Flow y no otra

Miramos tres opciones:

| Modelo | Cómo funciona | Por qué no (o por qué sí) |
|---|---|---|
| **GitHub Flow** | Solo `main` + ramas cortas que vuelven directo a main | Simple, pero no tiene dónde juntar cambios antes de producción. Para nosotros cada merge a main despliega, entonces queríamos una rama intermedia donde probar |
| **Trunk-based** | Todos commitean seguido a `main` y lo que no está listo se esconde con *feature flags* | Funciona bien en equipos con mucha automatización y deploys varias veces al día. Nos obligaba a meter feature flags al código y no lo necesitábamos |
| **Git Flow** ✅ | `main` + `develop` + ramas de feature y hotfix | Separa lo que está en producción de lo que está en desarrollo, y tiene un camino claro para los arreglos urgentes. Es lo que nos pedía el ramo y además calza con un pipeline donde main = producción |

La desventaja de Git Flow es que es más lento (todo pasa por develop primero) y que hay que
acordarse de devolver los hotfix a develop. Lo aceptamos porque el costo de romper producción
es más alto que el de esperar un PR más.

## Nombres de ramas

- Todo en minúsculas y con guiones: `feature/buscar-por-patente`, no `feature/BuscarPorPatente`
- Corto y que diga qué hace, no quién lo hizo: `hotfix/patente-con-espacios`, no `hotfix/lino`
- Un tema por rama. Si aparece otra cosa en el camino, va en otra rama

## Flujo de un feature

```bash
git checkout develop && git pull
git checkout -b feature/buscar-por-patente
# ...cambios, commits...
git push -u origin feature/buscar-por-patente
# abrir PR hacia develop -> el pipeline corre -> revisión -> merge
git branch -d feature/buscar-por-patente
```

Cuando develop tiene lo que queremos sacar, se abre un PR de `develop` a `main`. Al mergearlo
se despliega y se marca la versión con un tag (`v1.1.0`).

## Flujo de un hotfix

```bash
git checkout main && git pull
git checkout -b hotfix/patente-con-espacios
# ...arreglo + test que reproduce el bug...
git push -u origin hotfix/patente-con-espacios
# PR hacia main -> pipeline -> aprobación -> merge -> deploy -> tag v1.1.1
# después, PR de main hacia develop para que el arreglo no se pierda
```

Ese último paso es el que más se olvida. Si no se hace, el próximo release desde develop
vuelve a traer el bug.

## Commits

Seguimos **Conventional Commits**: `<tipo>: <qué cambia>` en minúsculas, en español y sin
punto final. El título dice **qué** y el cuerpo explica **por qué** y cómo.

| Tipo | Cuándo |
|---|---|
| `feat` | Funcionalidad nueva |
| `fix` | Arreglo de un bug |
| `docs` | Solo documentación |
| `ci` | Cambios al pipeline |
| `test` | Tests nuevos o arreglados |
| `refactor` | Cambio de código que no cambia comportamiento |
| `chore` | Mantenimiento (dependencias, configuración) |

Ejemplo:

```
fix: normalizar la patente antes de guardarla

Si alguien mandaba "ab cd 12" y despues "ABCD12", se guardaban como dos autos
distintos porque la comparacion era literal. Ahora se pasa a mayusculas y se
sacan los espacios en el service, antes de buscar duplicados.

Se agrega un test que reproduce el caso.
```

## Pull requests

- Todo PR usa la plantilla (`.github/pull_request_template.md`): qué cambia, por qué, cómo se probó
- Tiene que pasar el pipeline completo: tests, SonarCloud, Snyk, gitleaks y build de la imagen
- Los PR a `main` necesitan **1 aprobación** de alguien que no sea el autor. El archivo
  `CODEOWNERS` asigna el revisor solo
- Se mergea con *merge commit* (no squash) para que quede el historial de la rama

## Versiones

Cada merge a `main` se marca con un tag siguiendo *semver*: `vMAYOR.MENOR.PARCHE`.
Un release de features sube el MENOR (`v1.1.0`), un hotfix sube el PARCHE (`v1.1.1`).
La imagen en Docker Hub lleva el mismo tag, así se sabe qué código corre en cada versión.
