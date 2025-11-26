## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
library(sabRmetrics)
library(tidyverse)
library(janitor)
library(lme4)
library(forcats)
library(here)


## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
cluster <- parallel::makeCluster(parallel::detectCores())
data_statsapi <- sabRmetrics::download_statsapi(
 start_date = "2025-03-27",
 end_date = "2025-12-31",
 cl = cluster
)


## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
game_data <- data_statsapi$game %>%
  mutate(
    total_runs = score_away + score_home,
    run_differential = abs(score_away - score_home),
    one_run = as.integer(run_differential == 1),
    weekend = as.integer(wday(as.Date(date), label = TRUE) %in% c("Fri", "Sat", "Sun")),
    team_name_home = as.factor(team_name_home),
    team_name_away = as.factor(team_name_away)
  ) %>%
  select(game_id, team_name_away, team_name_home, total_runs, run_differential, one_run, weekend)

game_data


## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
event_data <- data_statsapi$event %>%
  select(game_id, event_index, event) %>%
  mutate(value = 1) %>%
  pivot_wider(
    id_cols = c(game_id, event_index),
    names_from = event,
    values_from = value,
    values_fill = 0
  ) %>%
  select(-event_index) %>%
  group_by(game_id) %>%
  summarize(
    across(everything(), sum),
    .groups = "drop"
  )
event_data


## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
data_statsapi$event %>%
  count(event) %>%
  arrange(desc(n))


## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
engagement_data <- read_csv(here("data", "engagement_data.csv")) %>%
  group_by(game_pk) %>%
  filter(n() == 2) %>%
  summarize(
    total_comments = sum(number_comments)
  )


## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
model_data <- game_data %>%
  inner_join(event_data, by="game_id") %>%
  inner_join(engagement_data, by=join_by(game_id == game_pk)) %>%
  clean_names()

model_data %>%
  write_csv(here("data", "model_data.csv"))


model_data


## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
mixed_effects_model <- lmer(
  total_comments ~ 
    total_runs + run_differential + weekend +
    single + double + triple + home_run +
    strikeout + walk + hit_by_pitch +
    sac_fly + sac_bunt +
    field_error +
    (1 | team_name_home) +
    (1 | team_name_away),
  data = model_data,
)


## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
summary(mixed_effects_model)

## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
fixed_effects <- fixef(mixed_effects_model)
model_coefficients <- tibble(event = names(fixed_effects), coefficient = fixed_effects) %>%
  filter(event != "(Intercept)") %>% 
  mutate(
    event = fct_reorder(event, coefficient),
    sign = if_else(coefficient >= 0, "Positive", "Negative"),
    event_label = str_replace_all(event, "_", " ") %>% str_to_title(),
    event_label = fct_reorder(event_label, coefficient)
  )

max_abs <- max(abs(model_coefficients$coefficient), na.rm = TRUE)
  
ggplot(model_coefficients, aes(x = event_label, y = coefficient, fill = sign)) +
  geom_col(width = 0.7) +
  geom_hline(yintercept = 0, linetype = "dashed") +
  coord_flip() +
  scale_y_continuous(
    limits = c(-max_abs, max_abs),
    expand = expansion(mult = c(0.05, 0.05))
    ) +
  scale_fill_manual(
    values = c("Positive" = "steelblue4","Negative" = "firebrick"),
    guide = "none"
    ) +
  labs(
    x = NULL,
    y = "Comments Added",
    title = "Comments Added Per Event" 
  ) +
  theme_minimal(base_size = 13) +
  theme(
    panel.grid.major.y = element_blank(),
    panel.grid.minor = element_blank()
  )

