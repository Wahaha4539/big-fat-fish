"""Pure data structures for the balance simulator. No numbers live here."""
from __future__ import annotations

from dataclasses import dataclass, field


@dataclass(frozen=True)
class TowerDef:
    id: str
    name: str
    tier: int
    cost_rice: float
    dmg: float
    atk_interval: float
    range: float
    projectile_speed: float
    splash_radius: float
    slow_pct: float
    slow_dur: float
    stun_dur: float
    stun_cd: float
    copy_coeff: float
    copy_max_layers: int
    notes: str = ""


@dataclass(frozen=True)
class EnemyDef:
    id: str
    hp: float
    speed: float
    armor: float
    reward_rice: float
    traits: str = "none"
    leak: float = 1.0  # pot damage when this enemy reaches the end
    # Enemy -> tower attacks (mirror BaseEnemy._configure_attack_stats;
    # zero damage = this enemy never attacks towers).
    atk_dmg: float = 0.0
    atk_interval: float = 0.0  # seconds between attack cycles
    atk_range: float = 0.0
    lamps_only: bool = False  # gull: only ever attacks lamp towers


@dataclass(frozen=True)
class WaveRow:
    level_id: str
    wave_idx: int
    enemy_id: str
    count: int
    interval: float
    spawn_delay: float


@dataclass(frozen=True)
class Level:
    id: str
    slots: dict  # slot_id -> (x, y), insertion order = file order
    adjacency: dict  # slot_id -> [slot_id, ...]
    path: list  # [(x, y), ...] first lane, kept for single-lane levels
    start_rice: float = 0.0
    pot_hp: int = 10
    default_placements: dict = field(default_factory=dict)
    # Optional full-game extensions (defaults reproduce the original
    # single-lane, unscaled behaviour exactly):
    paths: tuple = ()  # all lanes; empty means "use path"
    build_plan: tuple = ()  # ((slot_id, tower_id), ...) bought in order
    # between waves whenever the rice on hand covers the next item
    plans: tuple = ()  # ((name, placements_dict, build_plan), ...) named
    # alternative strategies; "combo" is the default fields above
    upgrades: tuple = ()  # (cost_mults, dmg_mults, interval_mults,
    # range_adds) per upgrade level 1..3; empty = upgrades unavailable
    hp_mult_by_wave: tuple = ()  # per-wave enemy HP multiplier, 1-based
    speed_mult: float = 1.0
    reward_mult: float = 1.0
    wave_income_base: float = 0.0  # rice granted after each cleared wave
    wave_income_per_wave: float = 0.0

    def lanes(self):
        return list(self.paths) if self.paths else [self.path]

    def hp_mult(self, wave_idx):
        if 1 <= wave_idx <= len(self.hp_mult_by_wave):
            return self.hp_mult_by_wave[wave_idx - 1]
        return 1.0


@dataclass
class EffectiveTower:
    """Attack stats a placed tower actually fights with (chef-resolved)."""
    slot_id: str
    tower_id: str
    source_id: str  # tower id the stats came from (== tower_id for non-chef)
    source_slot: str
    dmg: float
    atk_interval: float
    range: float
    projectile_speed: float
    splash_radius: float
    slow_pct: float
    slow_dur: float
    stun_dur: float
    stun_cd: float
    layers: int = 0  # copy depth: 0 = own stats, 1 = copied once
