#!/usr/bin/env bash
# Pruebas de aceptacion del ms-vehiculos contra la app levantada de verdad (app + MySQL).
# Las corre el pipeline antes de desplegar en produccion (IE13).
#
# Uso: ./scripts/pruebas-aceptacion.sh [url_base] [sha_esperado]
#   ./scripts/pruebas-aceptacion.sh http://localhost:9004
#   ./scripts/pruebas-aceptacion.sh http://localhost:9004 "$GITHUB_SHA"
set -euo pipefail

BASE="${1:-http://localhost:9004}"
SHA_ESPERADO="${2:-}"
API="$BASE/api/v1/vehiculos"
PATENTE="ACPT$(date +%S)$RANDOM"
PATENTE="${PATENTE:0:8}"
OK=0

pasa()  { OK=$((OK + 1)); echo "  ✔ $1"; }
falla() { echo "  ✘ $1"; echo; echo "Pruebas de aceptacion FALLIDAS ($OK pasaron antes del error)"; exit 1; }

# hace la peticion y deja el codigo en $CODE y el cuerpo en $BODY
pedir() {
  local metodo="$1" url="$2" datos="${3:-}"
  local salida
  if [ -n "$datos" ]; then
    salida=$(curl -s -w $'\n%{http_code}' -X "$metodo" "$url" -H 'Content-Type: application/json' -d "$datos")
  else
    salida=$(curl -s -w $'\n%{http_code}' -X "$metodo" "$url")
  fi
  CODE="${salida##*$'\n'}"
  BODY="${salida%$'\n'*}"
}

espera() { [ "$CODE" = "$1" ] || falla "$2 -> se esperaba HTTP $1 y llego $CODE: $BODY"; pasa "$2 (HTTP $CODE)"; }

echo "Pruebas de aceptacion contra $BASE"
echo

echo "Salud y trazabilidad"
pedir GET "$BASE/actuator/health"
espera 200 "health responde"
echo "$BODY" | grep -q '"status":"UP"' || falla "health no dice UP: $BODY"
pasa "status UP"
if [ -n "$SHA_ESPERADO" ]; then
  pedir GET "$BASE/actuator/info"
  echo "$BODY" | grep -q "$SHA_ESPERADO" || falla "/actuator/info no trae el commit $SHA_ESPERADO: $BODY"
  pasa "la app corriendo es el commit ${SHA_ESPERADO:0:7}"
fi

echo
echo "Crear"
VEHICULO="{\"patente\":\"$PATENTE\",\"marca\":\"Toyota\",\"modelo\":\"Yaris\",\"anio\":2020,\"color\":\"Rojo\",\"tipo\":\"Sedan\",\"disponible\":true}"
pedir POST "$API" "$VEHICULO"
espera 201 "crear vehiculo $PATENTE"
ID=$(echo "$BODY" | sed -n 's/.*"id":\([0-9]*\).*/\1/p')
[ -n "$ID" ] || falla "la respuesta del POST no trae id: $BODY"
pasa "se asigno id $ID"

pedir POST "$API" "$VEHICULO"
espera 409 "patente duplicada se rechaza"

pedir POST "$API" '{"patente":"","marca":"Toyota","modelo":"Yaris","anio":1900,"tipo":"Sedan","disponible":true}'
espera 400 "datos invalidos se rechazan"

echo
echo "Leer"
pedir GET "$API/$ID"
espera 200 "buscar por id"
echo "$BODY" | grep -q "\"patente\":\"$PATENTE\"" || falla "el vehiculo leido no es el creado: $BODY"
pasa "los datos coinciden"

pedir GET "$API"
espera 200 "listar"
echo "$BODY" | grep -q "$PATENTE" || falla "el listado no trae el vehiculo creado"
pasa "el listado incluye el vehiculo"

echo
echo "Actualizar"
pedir PUT "$API/$ID" "${VEHICULO/Rojo/Azul}"
espera 200 "actualizar color"
echo "$BODY" | grep -q '"color":"Azul"' || falla "el color no cambio: $BODY"
pasa "el cambio quedo guardado"

echo
echo "Borrar"
pedir DELETE "$API/$ID"
espera 204 "borrar"
pedir GET "$API/$ID"
espera 404 "el vehiculo borrado ya no existe"

echo
echo "Pruebas de aceptacion OK: $OK verificaciones"
