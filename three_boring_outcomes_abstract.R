## -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
library(tidyverse)
library(lme4)
library(here)

model_data <- read_csv(here("data", "model_data.csv"))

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
    title = "Comments Added Per Event",
  ) +
  theme_minimal(base_size = 13) +
  theme(
    panel.grid.major.y = element_blank(),
    panel.grid.minor = element_blank()
  )

