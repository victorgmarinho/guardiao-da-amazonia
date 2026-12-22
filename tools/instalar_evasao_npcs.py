#!/usr/bin/env python3
"""Ajusta desvio entre NPCs sobre o NavigationAgent2D ja instalado.

Use na raiz do projeto, com um commit/backup anterior:
  python3 tools/instalar_evasao_npcs.py --preview
  python3 tools/instalar_evasao_npcs.py
"""
from __future__ import annotations
import argparse
import difflib
from datetime import datetime
from pathlib import Path

GD = Path('scenes/market/customers/customer.gd')
SCENE = Path('scenes/market/customers/customer.tscn')
MARKER = '# EVASAO ENTRE NPCS - GUARDIAO'

NEW_MOVE = '''func move_towards_position(
\ttarget: Vector2
) -> void:
\t# Aguarda a sincronizacao da NavigationRegion2D.
\tvar nav_map: RID = navigation_agent.get_navigation_map()
\tif NavigationServer2D.map_get_iteration_id(nav_map) == 0:
\t\tvelocity = Vector2.ZERO
\t\tnavigation_agent.velocity = Vector2.ZERO
\t\treturn

\t# Atualiza o destino apenas quando ele realmente mudar.
\tif not _navigation_target_set or _navigation_target.distance_squared_to(target) > 1.0:
\t\t_navigation_target_set = true
\t\t_navigation_target = target
\t\tnavigation_agent.target_position = target

\tif navigation_agent.is_navigation_finished():
\t\tvelocity = Vector2.ZERO
\t\tnavigation_agent.velocity = Vector2.ZERO
\t\tplay_animation(&"idle")
\t\treturn

\tvar next_point: Vector2 = navigation_agent.get_next_path_position()
\tvar direction: Vector2 = global_position.direction_to(next_point)

\tif absf(direction.x) > 0.01:
\t\tclient_sprite.flip_h = direction.x < 0.0

\tplay_animation(&"walk_right")
\t# Envia a velocidade desejada ao simulador de evasao.
\t# A movimentacao real acontece em velocity_computed.
\tnavigation_agent.velocity = direction * speed
'''

NEW_CALLBACK = '''\n\nfunc _on_navigation_velocity_computed(safe_velocity: Vector2) -> void:
\t# Estados parados nao podem ser movidos pelo simulador.
\tif current_state not in [
\t\tState.ENTERING,
\t\tState.GOING_TO_SERVICE,
\t\tState.WANDERING,
\t\tState.LEAVING
\t]:
\t\tvelocity = Vector2.ZERO
\t\treturn

\tvelocity = safe_velocity
\tif velocity.length_squared() > 1.0:
\t\tmove_and_slide()
\telse:
\t\tplay_animation(&"idle")
'''

READY_INSERT = '''\t'''+MARKER+'''
\t# A prioridade do cliente ativo e maior; moradores cedem passagem.
\tnavigation_agent.avoidance_enabled = true
\tnavigation_agent.radius = 28.0
\tnavigation_agent.neighbor_distance = 160.0
\tnavigation_agent.max_neighbors = 8
\tnavigation_agent.time_horizon_agents = 1.25
\tnavigation_agent.max_speed = speed
\tnavigation_agent.avoidance_priority = 0.35 if is_ambient else 0.85
\tnavigation_agent.velocity_computed.connect(_on_navigation_velocity_computed)

'''

PROCESS_INSERT = '''func _physics_process(delta: float) -> void:
\t# Mantem NPCs parados registrados na evasao como obstaculos moveis.
\tif current_state not in [
\t\tState.ENTERING,
\t\tState.GOING_TO_SERVICE,
\t\tState.WANDERING,
\t\tState.LEAVING
\t]:
\t\tnavigation_agent.velocity = Vector2.ZERO
'''


def replace_once(s: str, old: str, new: str, what: str) -> str:
    n = s.count(old)
    if n != 1:
        raise ValueError(f'{what}: esperado exatamente 1 trecho, encontrado {n}. Nenhum arquivo sera alterado.')
    return s.replace(old, new, 1)


def update_gd(s: str) -> str:
    if MARKER in s:
        return s
    if '@onready var navigation_agent: NavigationAgent2D = $NavigationAgent2D' not in s:
        raise ValueError('NavigationAgent2D ainda nao parece integrado em customer.gd (instale o kit de navegacao primeiro).')
    s = replace_once(s,
        '\tinitial_spawn_position = global_position # Salva onde ele foi colocado\n\n',
        '\tinitial_spawn_position = global_position # Salva onde ele foi colocado\n\n' + READY_INSERT,
        'inicializacao do NPC')
    s = replace_once(s,
        'func _physics_process(delta: float) -> void:\n',
        PROCESS_INSERT,
        'inicio do ciclo de fisica')
    start = 'func move_towards_position(\n\ttarget: Vector2\n) -> void:\n'
    end = '\n\nfunc arrive_at_service() -> void:'
    a = s.find(start)
    b = s.find(end, a) if a >= 0 else -1
    if a < 0 or b < 0:
        raise ValueError('Nao reconheci a funcao move_towards_position. Envie seu customer.gd atual para ajuste manual.')
    # Evita remover indevidamente outra logica ou uma versao diferente.
    old_block = s[a:b]
    if 'navigation_agent.get_next_path_position()' not in old_block or 'move_and_slide()' not in old_block:
        raise ValueError('A funcao de movimento difere do kit anterior; nao substituirei automaticamente.')
    s = s[:a] + NEW_MOVE + NEW_CALLBACK + s[b:]
    return s


def update_scene(s: str) -> str:
    if 'avoidance_enabled = true\n' in s and 'radius = 14.0\n' in s:
        return s
    if '[node name="NavigationAgent2D" type="NavigationAgent2D" parent="."]' not in s:
        raise ValueError('customer.tscn nao contem NavigationAgent2D.')
    s = replace_once(s,
        '[sub_resource type="CircleShape2D" id="CircleShape2D_pm32s"]\nradius = 21.587032',
        '[sub_resource type="CircleShape2D" id="CircleShape2D_pm32s"]\nradius = 14.0',
        'raio da colisao fisica')
    s = replace_once(s,
        'avoidance_enabled = false',
        'avoidance_enabled = true\nradius = 28.0\nneighbor_distance = 160.0\nmax_neighbors = 8\ntime_horizon_agents = 1.25\nmax_speed = 120.0',
        'propriedades do NavigationAgent2D')
    return s


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument('--preview', action='store_true')
    args = ap.parse_args()
    if not Path('project.godot').is_file():
        ap.error('Execute na raiz do projeto, ao lado de project.godot')
    for path in [GD, SCENE]:
        if not path.is_file():
            ap.error(f'Arquivo nao encontrado: {path}')
    before = {path: path.read_text(encoding='utf-8') for path in [GD, SCENE]}
    # Importante: validar AMBOS antes de gravar qualquer coisa.
    after = {GD: update_gd(before[GD]), SCENE: update_scene(before[SCENE])}
    changes = [(p, before[p], after[p]) for p in [GD, SCENE] if before[p] != after[p]]
    if not changes:
        print('Ajustes ja aplicados; nenhuma alteracao necessaria.')
        return
    if args.preview:
        for p, old, new in changes:
            print(''.join(difflib.unified_diff(old.splitlines(keepends=True), new.splitlines(keepends=True), fromfile=str(p), tofile=str(p)+' (novo)')))
        print('\nPrevia concluida. Nenhum arquivo modificado.')
        return
    stamp = datetime.now().strftime('%Y%m%d_%H%M%S')
    for p, old, new in changes:
        backup = p.with_name(f'{p.name}.backup_{stamp}')
        backup.write_text(old, encoding='utf-8')
        p.write_text(new, encoding='utf-8')
        print(f'Atualizado: {p} | Backup: {backup}')
    print('Pronto. Teste a passagem central, os atendimentos e a saida dos clientes no Godot.')

if __name__ == '__main__':
    try:
        main()
    except ValueError as e:
        print('ERRO:', e)
        raise SystemExit(1)
